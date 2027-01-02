import Foundation
import SenseiCore
import Testing

@testable import Sensei

/// What the window shows. Everything is by id, so no database is needed.
@MainActor
struct AppSelectionTests {
    private let classID = UUID()
    private let otherClassID = UUID()
    private let sequenceID = UUID()
    private let sessionID = UUID()
    private let calendar: Calendar
    private let today: Date
    private let tomorrow: Date

    init() throws {
        var paris = Calendar(identifier: .gregorian)
        paris.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        calendar = paris
        today = try #require(paris.date(from: DateComponents(year: 2026, month: 9, day: 21, hour: 10)))
        tomorrow = try #require(paris.date(byAdding: .day, value: 1, to: today))
    }

    private func opened() -> AppSelection {
        let selection = AppSelection()
        selection.openSession(sessionID, of: sequenceID, ownerID: classID, today: today)
        return selection
    }

    private func sequence(_ selection: AppSelection, on day: Date) -> UUID? {
        selection.sequence.id(on: day, calendar: calendar)
    }

    private func session(_ selection: AppSelection, on day: Date) -> UUID? {
        selection.session.id(on: day, calendar: calendar)
    }

    @Test func aSessionOpensItsBoard() {
        let selection = opened()

        #expect(selection.section == .classes)
        #expect(selection.ownerID == classID)
        #expect(sequence(selection, on: today) == sequenceID)
        #expect(session(selection, on: today) == sessionID)
    }

    @Test func choicesLastUntilTheNextDay() {
        let selection = opened()

        #expect(sequence(selection, on: tomorrow) == nil)
        #expect(session(selection, on: tomorrow) == nil)
        // The class has no such limit.
        #expect(selection.ownerID == classID)
    }

    @Test func anotherClassForgetsTheChoicesButNotTheSameOne() {
        let selection = opened()

        selection.selectOwner(classID)
        #expect(session(selection, on: today) == sessionID)
        selection.selectOwner(otherClassID)
        #expect(sequence(selection, on: today) == nil)
        #expect(session(selection, on: today) == nil)
        selection.selectOwner(classID)
        #expect(sequence(selection, on: today) == nil)
    }

    @Test func anotherSequenceForgetsTheSession() {
        let selection = opened()
        let otherSequenceID = UUID()

        // The one already on screen, kept there while it is edited.
        selection.pickSequence(sequenceID, shown: sequenceID, today: today)
        #expect(session(selection, on: today) == sessionID)
        selection.pickSequence(otherSequenceID, shown: sequenceID, today: today)
        #expect(sequence(selection, on: today) == otherSequenceID)
        #expect(session(selection, on: today) == nil)
    }

    @Test func goingThroughTheSectionsKeepsTheBoard() {
        let selection = opened()

        selection.section = .home
        selection.section = .more
        selection.section = .classes
        #expect(selection.ownerID == classID)
        #expect(sequence(selection, on: today) == sequenceID)
        #expect(session(selection, on: today) == sessionID)
    }

    @Test func aRestoreKeepsTheClassAndForgetsTheChoices() {
        let selection = opened()

        selection.forgetChoices()
        #expect(selection.section == .classes)
        #expect(selection.ownerID == classID)
        #expect(sequence(selection, on: today) == nil)
        #expect(session(selection, on: today) == nil)
    }

    // MARK: The list of the classes

    @Test func theListOpensAboveTheLastClassAndClosesWithAnyChoice() {
        let selection = opened()
        let closings: [(String, @MainActor (AppSelection) -> Void)] = [
            ("class", { $0.openOwner(classID) }),
            ("sidebar class", { $0.sidebarItem = .owner(classID) }),
            ("sidebar section", { $0.choose(.section(.classes)) }),
            ("session", { $0.openSession(sessionID, of: sequenceID, ownerID: classID, today: today) }),
        ]
        for (name, close) in closings {
            selection.section = .home
            selection.showClassList()
            #expect(selection.section == .classes)
            #expect(selection.classesPath == [.list])
            // No class is on screen.
            #expect(selection.sidebarItem == .section(.classes))
            // Written back by the sidebar, this line does not close the list.
            selection.sidebarItem = selection.sidebarItem
            #expect(selection.showsClassList)
            close(selection)
            #expect(selection.classesPath.isEmpty, "\(name)")
            #expect(selection.section == .classes)
            #expect(selection.ownerID == classID)
            // The board was not left: its choices stay.
            #expect(session(selection, on: today) == sessionID)
        }
    }

    @Test func theClassesOpenOnTheLastClassAfterAnotherSection() {
        let selection = opened()

        selection.showClassList()
        selection.section = .home
        selection.section = .classes
        #expect(selection.classesPath.isEmpty)
        #expect(selection.ownerID == classID)
    }

    // MARK: The student of the inspector

    @Test func theStudentStaysWithTheirClassAndSequence() {
        let selection = opened()
        let student = DayChoice(UUID(), on: today)

        selection.student = student
        selection.section = .home
        selection.section = .classes
        selection.pickSequence(sequenceID, shown: sequenceID, today: today)
        #expect(selection.student == student)
        selection.pickSequence(UUID(), shown: sequenceID, today: today)
        #expect(selection.student == DayChoice())

        selection.student = student
        selection.selectOwner(otherClassID)
        #expect(selection.student == DayChoice())
    }

    @Test func aRestoreForgetsTheStudent() {
        let selection = opened()

        selection.student = DayChoice(UUID(), on: today)
        selection.forgetChoices()
        #expect(selection.student == DayChoice())
    }

    @Test func aSessionOpenedFromHomeShowsTheListOfTheDay() {
        let selection = opened()

        selection.showsTable = true
        selection.student = DayChoice(UUID(), on: today)
        selection.openSession(sessionID, of: sequenceID, ownerID: classID, today: today)
        #expect(!selection.showsTable)
        #expect(selection.student == DayChoice())
    }

    // MARK: The day picked at home

    @Test func theDayPickedAtHomeLastsUntilTheNextDay() {
        let selection = opened()
        #expect(selection.homeDay(on: today, calendar: calendar) == nil)
        #expect(!selection.showsAllLate(on: today, calendar: calendar))

        selection.pickHomeDay(tomorrow, today: today)
        selection.showAllLate(today: today)
        #expect(selection.homeDay(on: today, calendar: calendar) == tomorrow)
        #expect(selection.showsAllLate(on: today, calendar: calendar))
        // Neither another section nor another class changes what home shows.
        selection.section = .classes
        selection.selectOwner(otherClassID)
        selection.section = .home
        #expect(selection.homeDay(on: today, calendar: calendar) == tomorrow)
        #expect(selection.showsAllLate(on: today, calendar: calendar))

        #expect(selection.homeDay(on: tomorrow, calendar: calendar) == nil)
        #expect(!selection.showsAllLate(on: tomorrow, calendar: calendar))
        // What was asked yesterday does not come back with a new choice.
        selection.pickHomeDay(today, today: tomorrow)
        #expect(selection.homeDay(on: tomorrow, calendar: calendar) == today)
        #expect(!selection.showsAllLate(on: tomorrow, calendar: calendar))
    }

    @Test func aRestoreForgetsTheDayPickedAtHome() {
        let selection = opened()

        selection.pickHomeDay(tomorrow, today: today)
        selection.forgetChoices()
        #expect(selection.homeDay(on: today, calendar: calendar) == nil)
    }

    @Test func theSidebarFollowsTheSelection() {
        let selection = AppSelection()

        #expect(selection.sidebarItem == .section(.home))
        selection.sidebarItem = .section(.classes)
        // No class was shown yet.
        #expect(selection.sidebarItem == .section(.classes))
        selection.sidebarItem = .owner(classID)
        #expect(selection.section == .classes)
        #expect(selection.ownerID == classID)
        selection.sidebarItem = .section(.more)
        #expect(selection.section == .more)
        #expect(selection.sidebarItem == .section(.more))
        // Back to the class left before.
        selection.sidebarItem = .section(.classes)
        #expect(selection.sidebarItem == .owner(classID))
        // A list can deselect its row.
        selection.sidebarItem = nil
        #expect(selection.sidebarItem == .owner(classID))
    }

    @Test func activitiesSurviveTheBoardButNotRestoration() {
        let selection = AppSelection(section: .activities)
        let planned = UUID()
        selection.plannedSessionID = planned
        selection.activityFilter = .finished
        selection.foldedActivityOwners = [otherClassID]
        selection.activityLessonID = sessionID
        selection.openSession(sessionID, of: sequenceID, ownerID: classID, today: today)
        #expect(selection.section == .classes)
        selection.choose(.section(.activities))
        #expect(selection.activityLessonID == sessionID)
        #expect(selection.activityFilter == .finished)
        #expect(selection.foldedActivityOwners == [otherClassID])
        #expect(selection.plannedSessionID == planned)
        selection.forgetChoices()
        #expect(selection.activityLessonID == nil)
        #expect(selection.activityFilter == .current)
        #expect(selection.foldedActivityOwners.isEmpty)
        #expect(selection.plannedSessionID == nil)
    }

    @Test func theAppOpensAtHomeUnlessATestAsksForTheClasses() {
        #expect(AppSection.first(for: ["Sensei"]) == .home)
        #expect(AppSection.first(for: ["Sensei", "-demo"]) == .home)
        #expect(AppSection.first(for: ["Sensei", "-demo", "-open-classes"]) == .classes)
    }
}
