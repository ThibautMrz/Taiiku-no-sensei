import Combine
import PencilKit
import SenseiCore
import SwiftUI

/// Text editing and other sessions must never share undo actions with the page.
final class NotebookCanvas: PKCanvasView {
    private let history = UndoManager()
    override var undoManager: UndoManager? { history }
}

/// A draft lives only as long as its editor. Reuse its canvas (including undo
/// history) when the editor changes size. Never resample stored stroke coordinates.
@MainActor
final class NotebookDraft: NSObject, ObservableObject, PKCanvasViewDelegate {
    enum Instrument: String, CaseIterable {
        case pen = "Stylo", marker = "Surligneur", eraser = "Gomme"
    }

    let canvas = NotebookCanvas()
    let unreadable: Bool
    @Published var instrument = Instrument.pen { didSet { updateTool() } }
    @Published var color = Color.black { didSet { updateTool() } }
    @Published var text: String { didSet { changed() } }
    @Published private(set) var dirty = false
    @Published private(set) var failure: String?
    @Published private(set) var hasInk = false
    private var pending: Task<Void, Never>?
    private let session: ClassSession
    private let store: SenseiStore

    init(session: ClassSession, store: SenseiStore) {
        self.session = session
        self.store = store
        text = session.notebookPage?.text ?? ""
        let bytes = session.notebookPage?.drawing
        let restored = bytes.flatMap { try? PKDrawing(data: $0) }
        unreadable = bytes != nil && restored == nil
        super.init()
        if let restored {
            canvas.drawing = restored
            hasInk = !restored.strokes.isEmpty
        }
        canvas.overrideUserInterfaceStyle = .light
        canvas.drawingPolicy = UIDevice.current.userInterfaceIdiom == .pad ? .pencilOnly : .anyInput
        canvas.isScrollEnabled = false
        canvas.backgroundColor = .white
        canvas.isAccessibilityElement = true
        canvas.accessibilityLabel = "Schéma de la séance"
        canvas.accessibilityIdentifier = "notebook-canvas"
        updateTool()
        canvas.delegate = self
    }

    private func updateTool() {
        switch instrument {
        case .pen: canvas.tool = PKInkingTool(.pen, color: UIColor(color), width: 4)
        case .marker: canvas.tool = PKInkingTool(.marker, color: UIColor(color), width: 18)
        case .eraser: canvas.tool = PKEraserTool(.vector)
        }
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        hasInk = !canvasView.drawing.strokes.isEmpty
        changed()
    }

    private func changed() {
        guard !unreadable else { return }
        dirty = true
        pending?.cancel()
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(650)) } catch { return }
            self?.save()
        }
    }

    @discardableResult
    func save() -> Bool {
        pending?.cancel()
        pending = nil
        guard dirty, !unreadable, !session.isGone else { return true }
        let drawing = canvas.drawing
        let bytes = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        do {
            try store.writePage(text: text, drawing: bytes, of: session)
            dirty = false
            failure = nil
            return true
        } catch StoreError.drawingTooLarge {
            failure = "Le dessin dépasse 2 Mo. Efface quelques traits et réessaie."
        } catch {
            failure = "Enregistrement impossible. Vérifie l’espace libre et réessaie."
        }
        return false
    }
}

struct NotebookPaper: UIViewRepresentable {
    let canvas: PKCanvasView

    func makeUIView(context: Context) -> Paper {
        let paper = Paper()
        paper.clipsToBounds = true
        paper.addSubview(canvas)
        return paper
    }

    func updateUIView(_ uiView: Paper, context: Context) {}

    final class Paper: UIView {
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let canvas = subviews.first as? PKCanvasView, bounds.width > 0 else { return }
            let width = CGFloat(notebookPageWidth)
            let scale = bounds.width / width
            canvas.bounds = CGRect(x: 0, y: 0, width: width, height: width * 0.75)
            canvas.center = CGPoint(x: bounds.midX, y: bounds.midY)
            canvas.transform = CGAffineTransform(scaleX: scale, y: scale)
        }
    }
}
