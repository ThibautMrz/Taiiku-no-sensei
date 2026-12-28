import Foundation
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

    @Test func theAppOpensAtHomeUnlessATestAsksForTheClasses() {
        #expect(AppSection.first(for: ["Sensei"]) == .home)
        #expect(AppSection.first(for: ["Sensei", "-demo"]) == .home)
        #expect(AppSection.first(for: ["Sensei", "-demo", "-open-classes"]) == .classes)
    }
}
