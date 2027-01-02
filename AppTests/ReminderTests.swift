import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A class with a badminton sequence on Monday 7 and 14 September, at 8 h.
@MainActor
struct ReminderTests {
    private final class Center: ReminderCenter {
        struct Refusal: Error {}

        var accepts = true
        /// Those that wait, by their moment.
        var reminders: [Reminder] = []
        var onScreen: [HeldReminder] = []
        /// Each call of `add`, with its number from 1. The refused ones too.
        var added: [String] = []
        var refused: Set<Int> = []

        func authorize() async -> Bool { accepts }
        func isAuthorized() async -> Bool { accepts }
        func waiting() async -> [HeldReminder] { reminders.map(HeldReminder.init) }
        func shown() async -> [HeldReminder] { onScreen }
        func add(_ reminder: Reminder, isShown: Bool) async throws {
            added.append(reminder.id)
            if refused.contains(added.count) { throw Refusal() }
            if isShown {
                onScreen = onScreen.map { $0.id == reminder.id ? HeldReminder(reminder) : $0 }
            } else {
                remove(waiting: [reminder.id])
                reminders = (reminders + [reminder]).sorted { ($0.day, $0.minute) < ($1.day, $1.minute) }
            }
        }
        func remove(waiting ids: [String]) { reminders.removeAll { ids.contains($0.id) } }
        func remove(shown ids: [String]) { onScreen.removeAll { ids.contains($0.id) } }
    }

    private let database: TestDatabase
    private let store: SenseiStore
    private let sessions: [ClassSession]
    private let center = Center()
    private let defaults: UserDefaults
    private let scheduler: ReminderScheduler
    private let now: Date

    init() throws {
        database = try TestDatabase()
        store = database.store
        let schoolClass = database.schoolClass("2de 4")
        _ = database.student("Élève A", in: schoolClass)
        let sequence = try database.sequence(
            "Badminton", owner: .schoolClass(schoolClass), dates: [database.day(9, 7), database.day(9, 14)])
        sessions = sequence.sessionsByDate
        for session in sessions {
            try store.move(session, to: session.date, time: .newLesson(at: 480), place: "Gymnase A")
        }
        let name = "ReminderTests-\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: name))
        scheduler = ReminderScheduler(center: center, defaults: defaults, calendar: database.calendar)
        now = try database.day(9, 6, hour: 12)
    }

    private func moments() async -> [String] {
        await scheduler.update(from: database.context, now: now)
        return center.reminders.map { "\($0.kind.rawValue) \($0.day.text) \(hourText($0.minute))" }
    }

    @Test func nothingIsPlannedBeforeTheTeacherAsks() async {
        #expect(await moments().isEmpty)
        #expect(scheduler.kinds.isEmpty)
    }

    @Test func theRemindersFollowEachChange() async throws {
        await scheduler.set(.preparation, isOn: true, context: database.context)
        await scheduler.set(.attendance, isOn: true, context: database.context)
        #expect(
            await moments() == [
                "preparation 2026-09-06 18 h", "attendance 2026-09-07 9 h 50", "preparation 2026-09-13 18 h",
                "attendance 2026-09-14 9 h 50",
            ])
        #expect(center.reminders.first?.body == "2de 4 · Badminton. Il manque : objectif, déroulement.")
        #expect(!center.reminders.contains { ($0.title + $0.body).contains("Élève") })

        try store.prepare(sessions[0], objective: "Servir", notes: "", phases: [PhaseDraft(title: "Matchs")])
        try store.validate(sessions[0])
        try store.move(sessions[1], to: database.day(9, 15), time: .newLesson(at: 555), place: "Gymnase A")
        #expect(await moments() == ["preparation 2026-09-14 18 h", "attendance 2026-09-15 11 h 05"])

        try store.setCancelled(true, for: sessions[1])
        #expect(await moments().isEmpty)
        try store.setCancelled(false, for: sessions[1])
        let day = sessions[1].day
        try store.addBreak(named: "Pont", days: day...day)
        #expect(await moments().isEmpty)
    }

    /// What was shown stays while it is true, and is not planned again.
    @Test func aReminderAlreadyShownStaysWhileItIsTrue() async throws {
        await scheduler.set(.attendance, isOn: true, context: database.context)
        _ = await moments()
        let first = try #require(center.reminders.first)
        let later = try database.day(9, 8)
        center.reminders.removeFirst()
        center.onScreen = [HeldReminder(first)]
        center.added = []
        await scheduler.update(from: database.context, now: later)
        #expect(center.reminders.map(\.sessionID) == [sessions[1].id])
        #expect(center.onScreen == [HeldReminder(first)] && center.added.isEmpty)

        try store.validate(sessions[0])
        await scheduler.update(from: database.context, now: later)
        #expect(center.onScreen.isEmpty && center.reminders.count == 1)
    }

    /// The same reminder, with one thing less to do.
    @Test func aReminderAlreadyShownGetsItsNewWords() async throws {
        await scheduler.set(.preparation, isOn: true, context: database.context)
        _ = await moments()
        let first = try #require(center.reminders.first)
        center.reminders.removeFirst()
        center.onScreen = [HeldReminder(first)]
        try store.prepare(sessions[0], objective: "Servir", notes: "", phases: [])
        let evening = try database.day(9, 6, hour: 19)
        await scheduler.update(from: database.context, now: evening)
        #expect(center.onScreen.map(\.body) == ["2de 4 · Badminton. Il manque : déroulement."])
        #expect(center.reminders.count == 1)

        // Refused, the old words go: they would be wrong.
        try store.prepare(sessions[0], objective: "", notes: "", phases: [PhaseDraft(title: "Matchs")])
        center.refused = [center.added.count + 1]
        await scheduler.update(from: database.context, now: evening)
        #expect(center.onScreen.isEmpty)
    }

    /// Nothing is planned twice, and a change touches only its own reminder.
    @Test func onlyWhatChangesIsPlannedAgain() async throws {
        await scheduler.set(.preparation, isOn: true, context: database.context)
        await scheduler.set(.attendance, isOn: true, context: database.context)
        _ = await moments()
        #expect(center.reminders.count == 4)
        center.added = []
        _ = await moments()
        #expect(center.added.isEmpty)

        try store.prepare(sessions[1], objective: "Servir", notes: "", phases: [])
        _ = await moments()
        #expect(center.added.count == 1 && center.reminders.count == 4)
        #expect(center.reminders[2].body == "2de 4 · Badminton. Il manque : déroulement.")
    }

    /// The second of three is refused by the device. It is tried again the next time.
    @Test func aRefusedReminderLeavesTheOthers() async throws {
        let sequence = try #require(sessions[0].sequence)
        try store.addSession(on: database.day(9, 21), time: .newLesson(at: 480), place: "Gymnase A", to: sequence)
        center.refused = [2]
        defaults.set(true, forKey: "reminder-attendance")
        let scheduler = ReminderScheduler(center: center, defaults: defaults, calendar: database.calendar)

        await scheduler.update(from: database.context, now: now)
        #expect(center.added.count == 3)
        #expect(center.reminders.map(\.day.text) == ["2026-09-07", "2026-09-21"])

        await scheduler.update(from: database.context, now: now)
        #expect(center.added.count == 4)
        #expect(center.reminders.map(\.day.text) == ["2026-09-07", "2026-09-14", "2026-09-21"])
    }

    @Test func aRefusalLeavesTheReminderOff() async {
        center.accepts = false
        await scheduler.set(.attendance, isOn: true, context: database.context)
        #expect(scheduler.kinds.isEmpty && scheduler.isRefused)
        center.accepts = true
        await scheduler.set(.attendance, isOn: true, context: database.context)
        #expect(scheduler.kinds == [.attendance] && !scheduler.isRefused)
        // Kept for the next launch.
        let next = ReminderScheduler(center: center, defaults: defaults, calendar: database.calendar)
        #expect(next.kinds == [.attendance])
    }

    @Test func theTapFindsItsSession() async throws {
        await scheduler.set(.attendance, isOn: true, context: database.context)
        _ = await moments()
        let reminder = try #require(center.reminders.first)
        #expect(Reminder.Target(identifier: reminder.id) == .init(kind: .attendance, sessionID: sessions[0].id))
        #expect(Reminder.Target(identifier: "other") == nil)
        #expect(reminder.dateComponents == DateComponents(year: 2026, month: 9, day: 7, hour: 9, minute: 50))
    }
}

extension HeldReminder {
    fileprivate init(_ reminder: Reminder) { self.init(id: reminder.id, title: reminder.title, body: reminder.body) }
}
