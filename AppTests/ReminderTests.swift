import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A class with a badminton sequence on Monday 7 and 14 September, at 8 h.
@MainActor
struct ReminderTests {
    private final class Center: ReminderCenter {
        var accepts = true
        var reminders: [Reminder] = []
        var valid: Set<String> = []

        func authorize() async -> Bool { accepts }
        func isAuthorized() async -> Bool { accepts }
        func replace(with reminders: [Reminder], valid: Set<String>) async {
            self.reminders = reminders
            self.valid = valid
        }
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
        #expect(await moments().isEmpty && center.valid.isEmpty)
        try store.setCancelled(false, for: sessions[1])
        let day = sessions[1].day
        try store.addBreak(named: "Pont", days: day...day)
        #expect(await moments().isEmpty)
    }

    /// What was shown stays while it is true, and is not planned again.
    @Test func aReminderAlreadyShownStaysWhileItIsTrue() async throws {
        await scheduler.set(.attendance, isOn: true, context: database.context)
        await scheduler.update(from: database.context, now: try database.day(9, 8))
        #expect(center.reminders.map(\.sessionID) == [sessions[1].id])
        #expect(center.valid.count == 2)
        try store.validate(sessions[0])
        await scheduler.update(from: database.context, now: try database.day(9, 8))
        #expect(center.valid == Set(center.reminders.map(\.id)))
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
