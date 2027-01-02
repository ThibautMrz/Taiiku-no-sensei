import Foundation

/// A class or a group has one of these colours, from 0.
public let classColorCount = 8

/// The width of the page of a notebook, in points. A narrower screen shows it smaller:
/// the strokes never change.
public let notebookPageWidth = 768.0

/// The largest drawing of a page: 2 MB. An ordinary page is far below.
public let maxDrawingBytes = 2_000_000

/// The notebook in a backup. Missing before version 4.
extension BackupContent {
    public struct NotebookPage: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var sessionID: UUID
        public var text: String
        /// As PencilKit wrote it, so that its strokes can still be changed.
        public var drawing: Data?

        public init(id: UUID, sessionID: UUID, text: String, drawing: Data?) {
            self.id = id
            self.sessionID = sessionID
            self.text = text
            self.drawing = drawing
        }
    }

    var hasValidNotebook: Bool {
        let sessionIDs = Set(sessions.map(\.id))
        let colors = schoolClasses.map(\.colorIndex) + groups.map(\.colorIndex)
        return Set(notebookPages.map(\.id)).count == notebookPages.count
            && notebookPages.allSatisfy { sessionIDs.contains($0.sessionID) }
            && colors.allSatisfy { $0.map((0..<classColorCount).contains) ?? true }
    }

    /// One page for each session. Texts that differ are all kept, one after the other.
    /// Of several drawings the first is kept, and `lostDrawings` counts the different
    /// ones that are not. The order of the list changes nothing.
    func onePagePerSession() -> (pages: [NotebookPage], lostDrawings: Int) {
        let bySession = Dictionary(grouping: notebookPages, by: \.sessionID)
        guard bySession.count < notebookPages.count else { return (notebookPages, 0) }
        var lostDrawings = 0
        let pages = bySession.values.map { group -> NotebookPage in
            let sorted = group.sorted { $0.id.uuidString < $1.id.uuidString }
            var (page, texts, drawings): (NotebookPage, [String], [Data]) = (sorted[0], [], [])
            for other in sorted {
                if !other.text.isEmpty && !texts.contains(other.text) { texts.append(other.text) }
                if let drawing = other.drawing, !drawings.contains(drawing) { drawings.append(drawing) }
            }
            page.text = texts.joined(separator: "\n\n")
            page.drawing = drawings.first
            lostDrawings += max(drawings.count - 1, 0)
            return page
        }
        return (pages.sorted { $0.id.uuidString < $1.id.uuidString }, lostDrawings)
    }
}

/// Told before a restore is confirmed: two drawings do not replace each other.
public func lostDrawingText(_ count: Int) -> String {
    count > 1
        ? "\(count) dessins du carnet seront perdus : leur séance a déjà un autre dessin dans ce fichier."
        : "1 dessin du carnet sera perdu : sa séance a déjà un autre dessin dans ce fichier."
}
