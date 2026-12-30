import Foundation
import SenseiCore
import SwiftData

// The documents, the videos and the links. The rules of Models.swift apply here too.
// The files are on the disk: see "Lot F" in docs/parallel-development.md.

@Model final class LibraryItem {
    var id: UUID = UUID()
    var title: String = ""
    var activity: String = ""
    var kindRaw: String = "link"
    /// The address of a link. Empty for a file.
    var link: String = ""
    /// The SHA-256 of the file and its name on the disk. Empty for a link.
    var fileHash: String = ""
    /// The name it had when it was added, with its extension.
    var fileName: String = ""
    var byteCount: Int = 0
    var isArchived: Bool = false
    @Relationship(deleteRule: .cascade, inverse: \LibraryUse.item)
    var uses: [LibraryUse]?

    var kind: LibraryKind {
        get { LibraryKind(rawValue: kindRaw) ?? .link }
        set { kindRaw = newValue.rawValue }
    }

    init(
        title: String, activity: String, kind: LibraryKind, link: String = "", fileHash: String = "",
        fileName: String = "", byteCount: Int = 0, isArchived: Bool = false, id: UUID = UUID()
    ) {
        self.id = id
        self.title = title
        self.activity = activity
        kindRaw = kind.rawValue
        self.link = link
        self.fileHash = fileHash
        self.fileName = fileName
        self.byteCount = byteCount
        self.isArchived = isArchived
    }
}

/// An item used by a sequence or by a session, never both.
@Model final class LibraryUse {
    var id: UUID = UUID()
    var item: LibraryItem?
    var sequence: TeachingSequence?
    var session: ClassSession?

    init(id: UUID = UUID()) {
        self.id = id
    }
}
