import Foundation
import SenseiCore
import SwiftData

// The notebook. The rules of Models.swift apply here too.

/// What the teacher wrote and drew about a session, one page at most. Its class, its
/// activity and its day are those of the session: they are not copied.
@Model final class NotebookPage {
    var id: UUID = UUID()
    var text: String = ""
    /// As PencilKit wrote it, so that its strokes can still be changed. Nil without any.
    @Attribute(.externalStorage) var drawing: Data?
    var session: ClassSession?

    init(text: String = "", drawing: Data? = nil, id: UUID = UUID()) {
        self.id = id
        self.text = text
        self.drawing = drawing
    }
}
