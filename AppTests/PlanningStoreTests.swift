import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A class of one student with a badminton sequence on Monday 7 and 14 September, and
/// another class without any sequence.
@MainActor
struct PlanningStoreTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let classe: SchoolClass
    let other: SchoolClass
    let eleveA: Student
    let badminton: TeachingSequence
    let session1: ClassSession
    let session2: ClassSession
    let morning: LessonTime
    let afternoon: LessonTime

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
        classe = database.schoolClass("2de 4")
        other = database.schoolClass("1re 2")
        eleveA = database.student("Élève A", in: classe)
        badminton = try database.sequence(
            "Badminton", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 14)])
        session1 = badminton.sessionsByDate[0]
        session2 = badminton.sessionsByDate[1]
        morning = try #require(LessonTime(start: 480, duration: 60))
        afternoon = try #require(LessonTime(start: 840, duration: 115))
    }

    private struct SaveFailure: Error {}

    private var failingStore: SenseiStore {
        SenseiStore(context: context, calendar: database.calendar) { _ in throw SaveFailure() }
    }

    private func day(_ month: Int, _ day: Int) throws -> SchoolDay { store.day(try database.day(month, day)) }

    // MARK: Hours

    @Test func twoSessionsOfOneDayNeedTheirHours() throws {
        #expect(throws: StoreError.self) { try store.addSession(on: database.day(9, 7), time: morning, to: badminton) }
        try store.move(session1, to: database.day(9, 7), time: afternoon, place: " Gymnase A ")
        #expect(session1.time == afternoon && session1.place == "Gymnase A")

        let added = try store.addSession(on: database.day(9, 7), time: morning, to: badminton)

        #expect((badminton.sessions ?? []).inOrder().map(\.id) == [added.id, session1.id, session2.id])
        #expect(throws: StoreError.self) { try store.move(added, to: database.day(9, 7), time: afternoon, place: "") }
        #expect(throws: StoreError.self) { try store.move(added, to: database.day(9, 7), time: nil, place: "") }
        #expect(added.time == morning)
        #expect(!context.hasChanges)
    }

    @Test func theNextSessionsFollowWhenAsked() throws {
        let session3 = try store.addSession(on: database.day(9, 21), to: badminton)
        let session4 = try store.addSession(on: database.day(9, 28), to: badminton)
        let friday = try store.addSession(on: database.day(9, 25), to: badminton)
        try store.setCancelled(true, for: session3)
        #expect(store.next(after: session1).map(\.id) == [session2.id, session4.id])

        try store.move(session1, to: database.day(9, 8), time: morning, place: "Stade", withNext: true)

        #expect([session1, session2, session3, session4, friday].map(\.day) == [
            try day(9, 8), try day(9, 15), try day(9, 21), try day(9, 29), try day(9, 25),
        ])
        #expect(session4.time == morning && session4.place == "Stade")
        #expect(session3.time == nil && friday.time == nil)
        #expect(badminton.startDay == (try day(9, 8)))

        #expect(throws: SaveFailure.self) {
            try failingStore.move(session1, to: database.day(9, 7), time: nil, place: "", withNext: true)
        }
        #expect(session2.day == (try day(9, 15)) && session2.time == morning)
        #expect(!context.hasChanges)
    }

    @Test func aCancelledSessionCountsNowhere() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        #expect(store.needsValidation(session1, today: try database.day(9, 10)))
        try store.validate(session1)
        #expect(store.totals(for: eleveA, in: nil).absences == 1)

        try store.setCancelled(true, for: session1)
        try store.setCancelled(true, for: session2)
        try store.validate(session2)

        #expect(store.totals(for: eleveA, in: nil).absences == 0)
        #expect(!session2.isValidated)
        #expect(!store.needsValidation(session2, today: try database.day(9, 20)))
        try store.setCancelled(false, for: session1)
        #expect(store.totals(for: eleveA, in: nil).absences == 1)
    }

    // MARK: Slots

    @Test func aSequenceFollowsTheSlotsOutsideTheHolidays() throws {
        try store.addSlot(WeeklySlot(weekday: 1, time: afternoon, place: "Gymnase A"), to: .schoolClass(other))
        try store.addSlot(WeeklySlot(weekday: 4, cycle: .b, time: morning), to: .schoolClass(other))
        try store.startWeeksA(on: try day(10, 7))
        try store.addBreak(named: "Toussaint", days: try day(10, 19)...day(10, 30))

        let sequence = try store.createSequence(
            title: "Volley", activity: "Volley-ball", objective: "", start: database.day(10, 6), sessionCount: 4,
            owner: .schoolClass(other))

        let sessions = (sequence.sessions ?? []).inOrder()
        #expect(sessions.map(\.day) == [try day(10, 12), try day(10, 15), try day(11, 2), try day(11, 9)])
        #expect(sessions.map(\.time) == [afternoon, morning, afternoon, afternoon])
        #expect(sessions.map(\.place) == ["Gymnase A", "", "Gymnase A", "Gymnase A"])
        #expect(sequence.startDay == (try day(10, 12)))
    }

    /// A week B never comes while no week A is given.
    @Test func withoutASlotThatComesThereIsOneSessionEachWeek() throws {
        try store.addSlot(WeeklySlot(weekday: 4, cycle: .b, time: morning), to: .schoolClass(other))
        try store.addBreak(named: "Pont", days: try day(9, 14)...day(9, 14))
        let lessons = try store.lessons(from: day(9, 7), count: 3, for: .schoolClass(other))
        #expect(lessons == [Lesson(day: try day(9, 7)), Lesson(day: try day(9, 21)), Lesson(day: try day(9, 28))])
        #expect(try store.lessons(from: day(9, 7), count: 0, for: .schoolClass(other)).isEmpty)
    }

    @Test func theSlotsOfOneClassNeverMeet() throws {
        let owner = SequenceOwner.schoolClass(other)
        let first = try store.addSlot(WeeklySlot(weekday: 1, time: morning), to: owner)
        let later = try #require(LessonTime(start: 510, duration: 60))
        for time in [morning, later] {
            #expect(throws: StoreError.slotConflict(weekday: 1)) {
                try store.addSlot(WeeklySlot(weekday: 1, time: time), to: owner)
            }
        }
        // Another hour of the same day, and the same hour of another class.
        let second = try store.addSlot(WeeklySlot(weekday: 1, time: afternoon), to: owner)
        try store.addSlot(WeeklySlot(weekday: 1, time: morning), to: .schoolClass(classe))
        #expect(throws: StoreError.slotConflict(weekday: 1)) {
            try store.update(second, to: WeeklySlot(weekday: 1, cycle: .a, time: later))
        }
        #expect(second.slot?.time == afternoon)

        // Weeks A and B share an hour.
        try store.update(first, to: WeeklySlot(weekday: 1, cycle: .a, time: morning, place: "Stade"))
        try store.addSlot(WeeklySlot(weekday: 1, cycle: .b, time: morning), to: owner)
        #expect(other.timeSlots?.count == 3)
        #expect(!context.hasChanges)

        try store.startWeeksA(on: try day(9, 7))
        let lessons = try store.lessons(from: day(9, 7), count: 4, for: owner)
        #expect(lessons.map(\.day) == [try day(9, 7), try day(9, 7), try day(9, 14), try day(9, 14)])
        #expect(lessons.map(\.time) == [morning, afternoon, morning, afternoon])
    }

    /// As restored from a file: nothing is created with two sessions at once.
    @Test func slotsThatMeetCreateNoSession() throws {
        for _ in 0..<2 {
            let slot = TimeSlot(WeeklySlot(weekday: 1, time: morning))
            context.insert(slot)
            slot.schoolClass = other
        }
        try context.save()
        #expect(throws: StoreError.slotConflict(weekday: 1)) {
            _ = try store.createSequence(
                title: "", activity: "Volley-ball", objective: "", start: database.day(10, 5), sessionCount: 2,
                owner: .schoolClass(other))
        }
        #expect(throws: StoreError.slotConflict(weekday: 1)) {
            try store.copy(badminton, to: .schoolClass(other), from: try day(10, 5))
        }
        #expect(other.sequences?.isEmpty != false)
        #expect(!context.hasChanges)
    }

    @Test func aSlotChangesAndGoesWithoutItsSessions() throws {
        let slot = try store.addSlot(WeeklySlot(weekday: 1, time: morning), to: .schoolClass(classe))
        try store.update(slot, to: WeeklySlot(weekday: 2, cycle: .a, time: afternoon, place: " Stade "))
        #expect(slot.slot == WeeklySlot(weekday: 2, cycle: .a, time: afternoon, place: "Stade"))
        #expect(throws: SaveFailure.self) { try failingStore.delete(slot) }
        #expect(classe.timeSlots?.count == 1)
        try store.delete(slot)
        #expect(classe.timeSlots?.isEmpty == true)
        #expect(badminton.sessions?.count == 2)
    }

    // MARK: Preparation

    @Test func phasesFollowTheDrafts() throws {
        var drafts = [
            PhaseDraft(title: " Échauffement ", durationMinutes: 15), PhaseDraft(title: "Corps", durationMinutes: 60),
            PhaseDraft(title: "Bilan", durationMinutes: 10),
        ]
        try store.prepare(session1, objective: "", notes: "", phases: drafts)
        #expect(session1.phaseDrafts.map(\.title) == ["Échauffement", "Corps", "Bilan"])

        drafts.remove(at: 1)
        drafts.reverse()
        drafts.append(PhaseDraft(title: "Retour au calme", durationMinutes: 5))
        try store.prepare(session1, objective: "", notes: "", phases: drafts)

        #expect(session1.phaseDrafts.map(\.title) == ["Bilan", "Échauffement", "Retour au calme"])
        #expect(try context.fetchCount(FetchDescriptor<SessionPhase>()) == 3)
        #expect(!context.hasChanges)

        let before = session1.phaseDrafts
        #expect(throws: SaveFailure.self) {
            try failingStore.prepare(session1, objective: "A", notes: "B", phases: [PhaseDraft(title: "Autre")])
        }
        #expect(session1.objective.isEmpty && session1.notes.isEmpty)
        #expect(session1.phaseDrafts == before)
    }

    @Test func aCopyTakesThePreparationWithoutTheMarks() throws {
        let nets = try store.createItem(named: "Filets", quantity: 4)
        try store.prepare(
            session1, objective: "Servir", notes: "Court", phases: [PhaseDraft(title: "Matchs", details: "1 contre 1", durationMinutes: 40)])
        try store.book(2, of: nets, for: session1)
        try store.setReady(true, for: try #require(session1.bookings?.first))
        try store.validate(session1)

        let copy = try store.copy(badminton, to: .schoolClass(other), from: day(11, 2))

        let sessions = (copy.sessions ?? []).inOrder()
        #expect(copy.title == "Badminton" && other.sequences?.map(\.id) == [copy.id])
        #expect(sessions.map(\.day) == [try day(11, 2), try day(11, 9)])
        let first = try #require(sessions.first)
        #expect(first.objective == "Servir" && first.notes == "Court" && !first.isValidated)
        #expect(first.phaseDrafts.map(\.details) == ["1 contre 1"])
        #expect(first.phaseDrafts.map(\.id) != session1.phaseDrafts.map(\.id))
        #expect(first.bookings?.map(\.quantity) == [2] && first.bookings?.first?.isReady == false)
        #expect(first.attendances?.isEmpty != false)
        #expect(session1.phases?.count == 1 && session1.bookings?.count == 1)
    }

    @Test func aCopyKeepsEachLinkToTheLibrary() throws {
        let items = ["Ateliers", "La manchette"].map {
            LibraryItem(title: $0, activity: "", kind: .link, link: "https://example.com/\($0.count)")
        }
        items.forEach { context.insert($0) }
        func link(_ item: LibraryItem, _ place: (LibraryUse) -> Void) {
            let use = LibraryUse()
            context.insert(use)
            use.item = item
            place(use)
        }
        // The same document for the sequence and for its first session.
        link(items[0]) { $0.sequence = badminton }
        link(items[0]) { $0.session = session1 }
        link(items[1]) { $0.session = session2 }
        try context.save()

        let copy = try store.copy(badminton, to: .schoolClass(other), from: day(11, 2))

        let sessions = (copy.sessions ?? []).inOrder()
        #expect(copy.libraryUses?.map { $0.item?.title } == ["Ateliers"])
        #expect(sessions.map { $0.libraryUses?.compactMap { $0.item?.title } } == [["Ateliers"], ["La manchette"]])
        #expect(badminton.libraryUses?.count == 1 && session1.libraryUses?.count == 1)
        #expect(try context.fetchCount(FetchDescriptor<LibraryUse>()) == 6)
        #expect(try context.fetchCount(FetchDescriptor<LibraryItem>()) == 2)
    }

    @Test func aCopyDoesNotOverlapAnotherSequence() throws {
        #expect(throws: StoreError.self) { try store.copy(badminton, to: .schoolClass(classe), from: day(9, 10)) }
        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 1)
        #expect(!context.hasChanges)
    }

    // MARK: Equipment

    @Test func equipmentIsSharedByTheSessionsOfTheSameHours() throws {
        let balls = try store.createItem(named: " Ballons ", quantity: 12)
        #expect(balls.name == "Ballons")
        let volley = try database.sequence("Volley", owner: .schoolClass(other), dates: [database.day(9, 7)])
        let session = volley.sessionsByDate[0]
        try store.move(session, to: database.day(9, 7), time: afternoon, place: "")
        try store.move(session1, to: database.day(9, 7), time: afternoon, place: "")
        try store.book(8, of: balls, for: session)
        try store.book(6, of: balls, for: session1)
        try store.book(5, of: balls, for: session1)

        #expect(session1.bookings?.map(\.quantity) == [5])
        #expect(store.available(balls, for: session1) == 4)
        try store.setCancelled(true, for: session)
        #expect(store.available(balls, for: session1) == 12)

        try store.book(0, of: balls, for: session1)
        #expect(session1.bookings?.isEmpty == true)
        try store.delete(balls)
        #expect(try context.fetchCount(FetchDescriptor<EquipmentBooking>()) == 0)
        #expect(!context.hasChanges)
    }

    @Test func deletingASessionTakesItsPreparation() throws {
        let balls = try store.createItem(named: "Ballons", quantity: 12)
        try store.book(6, of: balls, for: session1)
        try store.prepare(session1, objective: "", notes: "", phases: [PhaseDraft(title: "Matchs")])
        try store.delete(session1)
        #expect(try context.fetchCount(FetchDescriptor<SessionPhase>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<EquipmentBooking>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<EquipmentItem>()) == 1)
    }
}
