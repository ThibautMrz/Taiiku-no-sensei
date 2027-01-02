import PencilKit
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

@MainActor
struct NotebookDraftTests {
    @Test func filtersAndWordsCanBeCombinedAcrossFields() {
        let id = UUID()
        let filter = NotebookFilter(query: " 2de  2 volley rotation ", ownerID: id, activity: "Volley-ball")
        let fields = ["2de 2 · Volley-ball", "Rotation du groupe"]
        #expect(filter.matches(owner: id, activity: "Volley-ball", fields: fields))
        #expect(!filter.matches(owner: UUID(), activity: "Volley-ball", fields: fields))
        #expect(!filter.matches(owner: id, activity: "Badminton", fields: fields))
        #expect(!filter.matches(owner: id, activity: "Volley-ball", fields: [fields[0]]))
    }

    @Test func eachPageHasItsOwnUndoHistoryAndBlackInkOnLightPaper() throws {
        let db = try TestDatabase()
        let sequence = try db.sequence(
            "Volley", owner: .schoolClass(db.schoolClass("Classe A")), dates: [db.day(9, 7)])
        let session = try #require(sequence.sessionsByDate.first)
        let first = NotebookDraft(session: session, store: db.store)
        let second = NotebookDraft(session: session, store: db.store)
        #expect(first.canvas.undoManager != nil)
        #expect(first.canvas.undoManager !== second.canvas.undoManager)
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            traits.performAsCurrent {
                let draft = NotebookDraft(session: session, store: db.store)
                #expect(draft.canvas.overrideUserInterfaceStyle == .light)
                #expect(draft.canvas.backgroundColor == .white)
                guard let tool = draft.canvas.tool as? PKInkingTool else {
                    Issue.record("Missing pen")
                    return
                }
                var red: CGFloat = 1, green: CGFloat = 1, blue: CGFloat = 1, alpha: CGFloat = 0
                let rgb = tool.color.resolvedColor(with: traits).getRed(
                    &red, green: &green, blue: &blue, alpha: &alpha)
                #expect(rgb && red < 0.01 && green < 0.01 && blue < 0.01 && alpha > 0.99)
            }
        }
    }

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

    @Test func editableDrawingSurvivesEncryptedRestoreAndCanBeChanged() async throws {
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
        let key = try #require(RecoveryKey(text: "TEST-TEST-TEST-TEST-TEST-TEST-TEST-1234"))
        let content = try BackupService(context: db.context).content()
        let backup = try await prepareBackup(content, createdAt: db.day(9, 8), key: key)
        guard case .encrypted(let envelope) = try backupFileKind(backup.file) else {
            Issue.record("Expected an encrypted backup")
            return
        }
        let opened = try await openBackup(envelope, with: key)
        let other = try TestDatabase()
        try BackupService(context: other.context).restore(opened.content)
        let sessions = try other.context.fetch(FetchDescriptor<ClassSession>())
        let recovered = try #require(sessions.first { $0.id == session.id })
        let restored = NotebookDraft(session: recovered, store: other.store)
        #expect(restored.canvas.drawing.strokes.count == 1)
        #expect(restored.text == "Courir")
        let extra = PKStroke(ink: PKInk(.pen, color: .red), path: path,
                             transform: CGAffineTransform(translationX: 0, y: 120))
        restored.canvas.drawing = PKDrawing(strokes: restored.canvas.drawing.strokes + [extra])
        restored.text = "Sauter"
        #expect(restored.save())
        let bytes = try #require(recovered.notebookPage?.drawing)
        let decoded = try PKDrawing(data: bytes)
        #expect(decoded.strokes.count == 2)
        #expect(decoded.strokes.first?.path.count == points.count)
        restored.canvas.drawing = PKDrawing()
        restored.text = ""
        #expect(restored.save())
        #expect(recovered.notebookPage == nil)
    }
}
