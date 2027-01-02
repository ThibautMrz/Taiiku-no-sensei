import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

@MainActor
struct NotebookStoreTests {
    private struct SaveFailure: Error {}

    private let database: TestDatabase
    private let store: SenseiStore
    private let schoolClass: SchoolClass
    private let sequence: TeachingSequence
    private let first: ClassSession
    private let last: ClassSession
    private let drawing = Data([1, 2, 3])

    init() throws {
        database = try TestDatabase()
        store = database.store
        schoolClass = database.schoolClass("2de 4")
        sequence = try database.sequence(
            "Badminton", owner: .schoolClass(schoolClass), dates: [database.day(9, 7), database.day(9, 14)])
        first = try #require(sequence.sessionsByDate.first)
        last = try #require(sequence.sessionsByDate.last)
    }

    private var failingStore: SenseiStore {
        SenseiStore(context: database.context, calendar: database.calendar) { _ in throw SaveFailure() }
    }

    /// Read past the objects in memory.
    private func saved() throws -> [BackupContent.NotebookPage] {
        try BackupService(context: ModelContext(database.container)).content().notebookPages
    }

    @Test func aPageLivesWithWhatIsWrittenInIt() throws {
        try store.writePage(text: " \n", drawing: Data(), of: first)
        #expect(try saved().isEmpty)

        try store.writePage(text: "Bon début\n", drawing: drawing, of: first)
        let page = try #require(try saved().first)
        #expect(page.sessionID == first.id && page.text == "Bon début\n" && page.drawing == drawing)

        try store.writePage(text: "", drawing: drawing, of: first)
        #expect(try saved() == [.init(id: page.id, sessionID: first.id, text: "", drawing: drawing)])

        try store.writePage(text: "", drawing: nil, of: first)
        #expect(try saved().isEmpty)
        #expect(first.notebookPage == nil)
        try store.writePage(text: "Encore", drawing: nil, of: first)
        #expect(try saved().map(\.text) == ["Encore"])
    }

    @Test func aDrawingTooLargeChangesNothing() throws {
        try store.writePage(text: "Avant", drawing: Data(count: maxDrawingBytes), of: first)
        #expect(throws: StoreError.drawingTooLarge) {
            try store.writePage(text: "Après", drawing: Data(count: maxDrawingBytes + 1), of: first)
        }
        #expect(first.notebookPage?.text == "Avant")
        #expect(!database.context.hasChanges)
    }

    @Test func aFailedSaveLeavesThePageAsItWas() throws {
        #expect(throws: SaveFailure.self) { try failingStore.writePage(text: "A", drawing: nil, of: first) }
        #expect(first.notebookPage == nil)

        try store.writePage(text: "Avant", drawing: drawing, of: first)
        #expect(throws: SaveFailure.self) { try failingStore.writePage(text: "Après", drawing: nil, of: first) }
        #expect(first.notebookPage?.text == "Avant" && first.notebookPage?.drawing == drawing)
        #expect(throws: SaveFailure.self) { try failingStore.writePage(text: "", drawing: nil, of: first) }
        #expect(first.notebookPage?.text == "Avant")
        #expect(try saved().map(\.text) == ["Avant"])
    }

    /// The page follows a session moved, cancelled or in the holidays. It goes with it.
    @Test func thePageFollowsItsSession() throws {
        for session in [first, last] { try store.writePage(text: "Page", drawing: drawing, of: session) }
        try store.move(first, to: database.day(9, 8))
        try store.setCancelled(true, for: first)
        try store.addBreak(named: "Pont", days: store.day(database.day(9, 8))...store.day(database.day(9, 9)))
        #expect(try saved().count == 2)

        try store.delete(first)
        #expect(try saved().map(\.sessionID) == [last.id])
        try store.delete(sequence)
        #expect(try saved().isEmpty)
    }

    @Test func thePagesOfAClassGoWithIt() throws {
        try store.writePage(text: "Page", drawing: drawing, of: first)
        #expect(throws: SaveFailure.self) { try failingStore.delete(schoolClass) }
        #expect(try saved().count == 1)
        try store.delete(schoolClass)
        #expect(try database.context.fetchCount(FetchDescriptor<NotebookPage>()) == 0)
    }

    @Test func aColorIsKeptOrForgotten() throws {
        let owner = SequenceOwner.schoolClass(schoolClass)
        try store.setColor(7, of: owner)
        #expect(schoolClass.colorIndex == 7)
        try store.setColor(classColorCount, of: owner)
        #expect(schoolClass.colorIndex == 7)
        #expect(throws: SaveFailure.self) { try failingStore.setColor(1, of: owner) }
        #expect(schoolClass.colorIndex == 7)
        try store.setColor(nil, of: owner)
        #expect(schoolClass.colorIndex == nil)
    }
}
