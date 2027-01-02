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
        morning = try #require(LessonTime.newLesson(at: 480))
        afternoon = try #require(LessonTime.newLesson(at: 840))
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

    // MARK: Common hours

    /// The day, the hour and the place are given once. Both ends of a break are left out.
    @Test func aNewSequenceHasTheSameHoursEveryWeek() throws {
        try store.addBreak(named: "Pont", days: day(10, 12)...day(10, 19))
        let slot = WeeklySlot(weekday: 1, time: morning, place: " Gymnase A ")
        let plan = try store.plan(from: day(10, 5), count: 3, following: .weekly(slot), for: .schoolClass(other))
        #expect(plan.skipped == [.init(day: try day(10, 12), name: "Pont"), .init(day: try day(10, 19), name: "Pont")])

        let sequence = try store.createSequence(
            title: "", activity: "Volley-ball", objective: "", start: database.day(10, 5), sessionCount: 3,
            following: .weekly(slot), owner: .schoolClass(other))

        let sessions = (sequence.sessions ?? []).inOrder()
        #expect(sessions.map(\.day) == [try day(10, 5), try day(10, 26), try day(11, 2)])
        #expect(sessions.allSatisfy { $0.time == morning && $0.place == "Gymnase A" })
        #expect(other.timeSlots?.isEmpty != false)
    }

    /// Only the day asked changes, to the minute, and the usual hours stay those of the others.
    @Test func anExceptionLeavesTheOtherWeeks() throws {
        let slot = WeeklySlot(weekday: 1, time: morning, place: "Gymnase A")
        let sequence = try store.createSequence(
            title: "", activity: "Volley-ball", objective: "", start: database.day(10, 5), sessionCount: 3,
            following: .weekly(slot), owner: .schoolClass(other))
        let sessions = (sequence.sessions ?? []).inOrder()
        let later = try #require(LessonTime.newLesson(at: 555))

        try store.move(sessions[1], to: database.day(10, 12), time: later, place: "Stade")

        #expect(sessions.map(\.time) == [morning, later, morning])
        #expect(lessonTimeText(sessions[1].time) == "9 h 15 – 11 h 05")
        #expect(sessions.map(\.place) == ["Gymnase A", "Stade", "Gymnase A"])
        let usual = store.usualLesson(of: sequence)
        #expect(usual?.start == 480 && usual?.place == "Gymnase A")
        #expect(store.usualLesson(of: badminton) == nil)
    }

    /// A slot made before the rule of 110 minutes gives lessons of 110 minutes. The
    /// sessions that exist keep their duration, even when they move.
    @Test func onlyNewLessonsLast110Minutes() throws {
        let short = try #require(LessonTime(start: 480, duration: 55))
        let slot = TimeSlot(WeeklySlot(weekday: 1, time: short))
        context.insert(slot)
        slot.schoolClass = other
        try store.move(session1, to: database.day(9, 7), time: short, place: "")
        let sequence = try store.createSequence(
            title: "", activity: "Volley-ball", objective: "", start: database.day(10, 5), sessionCount: 1,
            owner: .schoolClass(other))
        #expect(sequence.sessions?.first?.time == morning)
        #expect(session1.time == short)
        #expect(slot.durationMinutes == 55)
    }

    // MARK: What to check

    @Test func whatIsAlreadyTakenIsTold() throws {
        try store.move(session1, to: database.day(9, 7), time: morning, place: "Gymnase A")
        try store.addBreak(named: "Pont", days: day(9, 14)...day(9, 14))
        let owner = SequenceOwner.schoolClass(other)
        let lessons = [
            Lesson(day: try day(9, 7), time: morning, place: "gymnase a"),
            Lesson(day: try day(9, 7), time: afternoon, place: "Gymnase A"), Lesson(day: try day(9, 14), time: morning),
        ]
        #expect(
            try store.warnings(for: lessons, of: owner)
                == [["Même lieu que 2de 4"], [], ["Ce jour est sans cours : Pont."]])
        // A session that moves is not in its own way.
        let same = [Lesson(day: try day(9, 7), time: morning, place: "Gymnase A")]
        #expect(try store.warnings(for: same, of: .schoolClass(classe), replacing: [session1]) == [[]])
        try store.setCancelled(true, for: session1)
        #expect(try store.warnings(for: [lessons[0]], of: owner) == [[]])
        #expect(try store.warnings(for: [], of: owner).isEmpty)
    }

    @Test func aBreakAddedLaterChangesNoSession() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        try store.prepare(session1, objective: "Servir", notes: "", phases: [])
        let days = try day(9, 7)...day(9, 13)
        try store.addBreak(named: "Fermeture", days: days)

        #expect(try store.sessions(during: days).map(\.id) == [session1.id])
        #expect(session1.day == (try day(9, 7)) && session1.objective == "Servir" && !session1.isCancelled)
        #expect(session1.attendances?.count == 1)
        let snapshot = PlanningSnapshot(
            classes: [classe], groups: [], breaks: try context.fetch(FetchDescriptor<SchoolBreak>()),
            letters: WeekLetters(firstWeeks: []))
        #expect(snapshot.entries(on: try day(9, 7)).map(\.breakName) == ["Fermeture"])
        #expect(snapshot.entries(on: try day(9, 14)).map(\.breakName) == [nil])

        try store.setCancelled(true, for: session1)
        #expect(try store.sessions(during: days).isEmpty)
    }

    @Test func withoutAnySlotThereIsOneSessionEachWeek() throws {
        try store.addBreak(named: "Pont", days: try day(9, 14)...day(9, 14))
        let lessons = try store.plan(from: day(9, 7), count: 3, for: .schoolClass(other)).lessons
        #expect(lessons == [Lesson(day: try day(9, 7)), Lesson(day: try day(9, 21)), Lesson(day: try day(9, 28))])
        #expect(try store.plan(from: day(9, 7), count: 0, for: .schoolClass(other)).lessons.isEmpty)
    }

    private func sequenceCount() throws -> Int { try context.fetchCount(FetchDescriptor<TeachingSequence>()) }

    /// A week A never comes while none is given: no lesson on another day instead.
    @Test func aSlotThatNeverComesCreatesNothing() throws {
        let owner = SequenceOwner.schoolClass(other)
        try store.addSlot(WeeklySlot(weekday: 4, cycle: .a, time: morning), to: owner)
        #expect(try store.plan(from: day(9, 7), count: 2, for: owner).lessons.isEmpty)
        #expect(throws: StoreError.tooFewLessons(found: 0, asked: 2)) {
            try store.copy(badminton, to: owner, from: day(9, 7))
        }
        #expect(throws: StoreError.tooFewLessons(found: 0, asked: 6)) {
            try store.createSequence(
                title: "", activity: "Danse", objective: "", start: database.day(9, 7), sessionCount: 6, owner: owner)
        }
        #expect(try sequenceCount() == 1 && !context.hasChanges)

        try store.startWeeksA(on: try day(9, 7))
        let copy = try store.copy(badminton, to: owner, from: day(9, 7))
        #expect((copy.sessions ?? []).inOrder().map(\.day) == [try day(9, 10), try day(9, 24)])
    }

    /// Two weeks are left before a closure of more than two years.
    @Test func aCopyIsNeverShortened() throws {
        try store.addSession(on: database.day(9, 21), to: badminton)
        let end = store.day(try database.day(12, 31, year: 2028))
        try store.addBreak(named: "Travaux", days: try day(10, 19)...end)
        let weekly = LessonSchedule.weekly(WeeklySlot(weekday: 1, time: morning))
        for schedule in [weekly, .slots] {
            #expect(throws: StoreError.tooFewLessons(found: 2, asked: 3)) {
                try store.copy(badminton, to: .schoolClass(other), from: day(10, 5), following: schedule)
            }
        }
        #expect(try sequenceCount() == 1 && !context.hasChanges)
        let text = refusalText(.tooFewLessons(found: 2, asked: 3), owner: nil)
        #expect(text.hasPrefix("Seulement 2 dates trouvées sur 3"))
    }

    /// Both are older than the rule of 110 minutes. They stay as they are.
    @Test func anOldSlotTooLateGivesNoNewLesson() throws {
        let owner = SequenceOwner.schoolClass(other)
        let slot = TimeSlot(WeeklySlot(weekday: 1, time: try #require(LessonTime(start: 1330, duration: 55))))
        context.insert(slot)
        slot.schoolClass = other
        #expect(try store.plan(from: day(9, 7), count: 1, for: owner).lessons.first?.time?.end == 1440)

        slot.startMinute = 1350
        try context.save()
        #expect(throws: StoreError.lateSlot(weekday: 1, start: 1350)) {
            try store.copy(badminton, to: owner, from: day(9, 7))
        }
        #expect(slot.durationMinutes == 55)
        #expect(try sequenceCount() == 1 && !context.hasChanges)
        #expect(refusalText(.lateSlot(weekday: 1, start: 1350), owner: nil).contains("lundi à 22 h 30"))
        // Another slot can still be added, and this one corrected.
        try store.addSlot(WeeklySlot(weekday: 2, time: morning), to: owner)
        try store.update(slot, to: WeeklySlot(weekday: 1, time: morning))
        #expect(slot.durationMinutes == 110)
    }

    @Test func theSlotsOfOneClassNeverMeet() throws {
        let owner = SequenceOwner.schoolClass(other)
        let first = try store.addSlot(WeeklySlot(weekday: 1, time: morning), to: owner)
        let later = try #require(LessonTime.newLesson(at: 510))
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
        let lessons = try store.plan(from: day(9, 7), count: 4, for: owner).lessons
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
