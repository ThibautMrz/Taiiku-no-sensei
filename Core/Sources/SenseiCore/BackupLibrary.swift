import Foundation

/// The raw values are stored: they never change.
public enum LibraryKind: String, Codable, CaseIterable, Sendable {
    case word, pdf, video, link
}

/// A SHA-256 in lowercase hexadecimal. It is the name of a file on the disk: nothing
/// else may be one, as a path from a backup could lead anywhere.
public func isFileHash(_ text: String) -> Bool {
    text.utf8.count == 64 && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
}

/// The library in a backup, without its files. Missing before version 3.
extension BackupContent {
    public struct LibraryItem: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var title: String
        public var activity: String
        public var kind: LibraryKind
        /// The address of a link. Empty for a file.
        public var link: String
        /// Empty for a link.
        public var fileHash: String
        public var fileName: String
        public var byteCount: Int
        public var isArchived: Bool

        public init(
            id: UUID, title: String, activity: String, kind: LibraryKind, link: String, fileHash: String,
            fileName: String, byteCount: Int, isArchived: Bool
        ) {
            self.id = id
            self.title = title
            self.activity = activity
            self.kind = kind
            self.link = link
            self.fileHash = fileHash
            self.fileName = fileName
            self.byteCount = byteCount
            self.isArchived = isArchived
        }

        /// A link has a web address, and anything else has a file.
        public var isValid: Bool {
            if kind == .link {
                let scheme = URL(string: link)?.scheme?.lowercased()
                return fileHash.isEmpty && (scheme == "https" || scheme == "http")
            }
            return link.isEmpty && isFileHash(fileHash) && byteCount >= 0
        }
    }

    /// An item used by a sequence or by a session, never both.
    public struct LibraryUse: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var itemID: UUID
        public var sequenceID: UUID?
        public var sessionID: UUID?

        public init(id: UUID, itemID: UUID, sequenceID: UUID?, sessionID: UUID?) {
            self.id = id
            self.itemID = itemID
            self.sequenceID = sequenceID
            self.sessionID = sessionID
        }
    }

    var hasValidLibrary: Bool {
        guard Set(library.map(\.id)).count == library.count, Set(libraryUses.map(\.id)).count == libraryUses.count
        else { return false }
        let itemIDs = Set(library.map(\.id))
        let sequenceIDs = Set(sequences.map(\.id))
        let sessionIDs = Set(sessions.map(\.id))
        return library.allSatisfy(\.isValid)
            && libraryUses.allSatisfy { use in
                guard itemIDs.contains(use.itemID) else { return false }
                return switch (use.sequenceID, use.sessionID) {
                case (let id?, nil): sequenceIDs.contains(id)
                case (nil, let id?): sessionIDs.contains(id)
                default: false
                }
            }
    }
}
