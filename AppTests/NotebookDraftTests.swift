import PencilKit
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

@MainActor
struct NotebookDraftTests {
    @Test func unreadableDataIsNeverReplaced() throws {
        let db = try TestDatabase()
        let sequence = try db.sequence(
            "Volley", owner: .schoolClass(db.schoolClass("Classe A")), dates: [db.day(9, 7)])
        let session = try #require(sequence.sessionsByDate.first)
        let bytes = Data([1, 2, 3])
        try db.store.writePage(text: "Conserver", drawing: bytes, of: session)
        let draft = NotebookDraft(session: session, store: db.store)
        #expect(draft.unreadable)
        draft.text = "Remplacer"
        draft.save()
        #expect(session.notebookPage?.drawing == bytes)
        #expect(session.notebookPage?.text == "Conserver")
    }

    @Test func editableDrawingSurvivesTextChangeAndCanBeErased() throws {
        let db = try TestDatabase()
        let sequence = try db.sequence(
            "Volley", owner: .schoolClass(db.schoolClass("Classe A")), dates: [db.day(9, 7)])
        let session = try #require(sequence.sessionsByDate.first)
        let points = (0..<8).map { i in
            PKStrokePoint(
                location: CGPoint(x: 10 * i, y: 80), timeOffset: Double(i) / 10,
                size: CGSize(width: 4, height: 4), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let path = PKStrokePath(controlPoints: points, creationDate: try db.day(9, 7))
        let stroke = PKStroke(ink: PKInk(.pen, color: .blue), path: path)
        let draft = NotebookDraft(session: session, store: db.store)
        draft.canvas.drawing = PKDrawing(strokes: [stroke])
        draft.text = "Courir"
        #expect(draft.save())
        let restored = NotebookDraft(session: session, store: db.store)
        #expect(restored.canvas.drawing.strokes.count == 1)
        restored.text = "Sauter"
        #expect(restored.save())
        let bytes = try #require(session.notebookPage?.drawing)
        let decoded = try PKDrawing(data: bytes)
        #expect(decoded.strokes.first?.path.count == points.count)
        restored.canvas.drawing = PKDrawing()
        restored.text = ""
        #expect(restored.save())
        #expect(session.notebookPage == nil)
    }
}
