import Foundation
import SenseiCore
import SwiftData

/// The notebook and the colours of the classes. As everywhere in the store, a change is
/// saved before the method returns.
extension SenseiStore {
    /// Creates, changes or deletes the page of the session: one without text nor
    /// drawing does not exist. Nothing is saved when nothing changed.
    func writePage(text: String, drawing: Data?, of session: ClassSession) throws {
        let text = text.trimmed.isEmpty ? "" : text
        let drawing = drawing?.isEmpty == true ? nil : drawing
        guard drawing?.count ?? 0 <= maxDrawingBytes else { throw StoreError.drawingTooLarge }
        let isEmpty = text.isEmpty && drawing == nil

        guard let page = session.notebookPage else {
            if isEmpty { return }
            let page = NotebookPage(text: text, drawing: drawing)
            context.insert(page)
            page.session = session
            try save { page.session = nil }
            return
        }
        if isEmpty {
            page.session = nil
            context.delete(page)
            try save { page.session = session }
            return
        }
        let old = (text: page.text, drawing: page.drawing)
        guard text != old.text || drawing != old.drawing else { return }
        page.text = text
        page.drawing = drawing
        try save {
            page.text = old.text
            page.drawing = old.drawing
        }
    }

    /// Nil goes back to the colour that the app chooses. Another number than one of the
    /// colours changes nothing.
    func setColor(_ index: Int?, of owner: SequenceOwner) throws {
        guard index.map((0..<classColorCount).contains) ?? true else { return }
        switch owner {
        case .schoolClass(let schoolClass):
            let old = schoolClass.colorIndex
            schoolClass.colorIndex = index
            try save { schoolClass.colorIndex = old }
        case .group(let group):
            let old = group.colorIndex
            group.colorIndex = index
            try save { group.colorIndex = old }
        }
    }
}
