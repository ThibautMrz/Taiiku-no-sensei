import Foundation
import SenseiCore
import SwiftData

enum LibraryDestination {
    case sequence(TeachingSequence)
    case session(ClassSession)

    var isGone: Bool {
        switch self {
        case .sequence(let sequence): sequence.isGone
        case .session(let session): session.isGone
        }
    }

    var name: String {
        guard !isGone else { return "Indisponible" }
        switch self {
        case .sequence(let sequence): return sequence.title.isEmpty ? sequence.activity : sequence.title
        case .session: return "Séance"
        }
    }

    func matches(_ use: LibraryUse) -> Bool {
        guard !isGone, !use.isGone else { return false }
        switch self {
        case .sequence(let sequence):
            guard use.session == nil, let linked = use.sequence, !linked.isGone else { return false }
            return linked.id == sequence.id
        case .session(let session):
            guard use.sequence == nil, let linked = use.session, !linked.isGone else { return false }
            return linked.id == session.id
        }
    }

    func connect(_ use: LibraryUse) {
        switch self {
        case .sequence(let sequence): use.sequence = sequence
        case .session(let session): use.session = session
        }
    }
}

extension LibraryItem {
    /// Build a value snapshot before a disk operation.
    var libraryResource: LibraryResource? {
        guard !isGone, kind != .link else { return nil }
        let resource = LibraryResource(hash: fileHash, byteCount: byteCount)
        return resource.isValid ? resource : nil
    }
}

extension SenseiStore {
    func libraryItems() throws -> [LibraryItem] {
        try context.fetch(FetchDescriptor<LibraryItem>()).filter { !$0.isGone }
    }

    func libraryResources() throws -> Set<LibraryResource> {
        Set(try libraryItems().compactMap(\.libraryResource))
    }

    /// Keep a hash even if metadata about its length is malformed.
    func libraryHashes() throws -> Set<String> {
        Set(try libraryItems().filter { isFileHash($0.fileHash) }.map(\.fileHash))
    }

    @discardableResult
    func addLibraryFile(_ file: LibraryStoredFile, title: String, activity: String) throws -> LibraryItem {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw LibraryFailure.emptyTitle }
        guard file.kind != .link, isFileHash(file.hash), (0...maxLibraryFileBytes).contains(file.byteCount)
        else { throw LibraryFailure.mismatchedHash }
        let item = LibraryItem(title: title, activity: activity.trimmingCharacters(in: .whitespacesAndNewlines),
                               kind: file.kind, fileHash: file.hash, fileName: file.name, byteCount: file.byteCount)
        context.insert(item)
        // If saving fails, the disk file remains an orphan for the next launch.
        try save()
        return item
    }

    @discardableResult
    func addLibraryLink(title: String, activity: String, address: String) throws -> LibraryItem {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw LibraryFailure.emptyTitle }
        guard isWebAddress(address) else { throw LibraryFailure.invalidAddress }
        let item = LibraryItem(title: title, activity: activity.trimmingCharacters(in: .whitespacesAndNewlines),
                               kind: .link, link: address)
        context.insert(item)
        try save()
        return item
    }

    func updateLibraryItem(_ item: LibraryItem, title: String, activity: String, address: String? = nil) throws {
        guard !item.isGone else { throw LibraryFailure.unavailable }
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw LibraryFailure.emptyTitle }
        let old = (item.title, item.activity, item.link)
        let newAddress = address?.trimmingCharacters(in: .whitespacesAndNewlines) ?? item.link
        if item.kind == .link, !isWebAddress(newAddress) { throw LibraryFailure.invalidAddress }
        item.title = title
        item.activity = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        if item.kind == .link { item.link = newAddress }
        try save {
            (item.title, item.activity, item.link) = old
        }
    }

    /// The new file is imported and verified before changing metadata.
    /// The previous file is still used by any other item that references it.
    func replaceLibraryFile(_ item: LibraryItem, with file: LibraryStoredFile) throws {
        guard !item.isGone, item.kind != .link, file.kind == item.kind else { throw LibraryFailure.unsupportedFile }
        guard isFileHash(file.hash), (0...maxLibraryFileBytes).contains(file.byteCount)
        else { throw LibraryFailure.mismatchedHash }
        let old = (item.fileHash, item.fileName, item.byteCount)
        item.fileHash = file.hash
        item.fileName = file.name
        item.byteCount = file.byteCount
        try save {
            (item.fileHash, item.fileName, item.byteCount) = old
        }
    }

    func archiveLibraryItem(_ item: LibraryItem, archived: Bool) throws {
        guard !item.isGone else { throw LibraryFailure.unavailable }
        let previous = item.isArchived
        item.isArchived = archived
        try save { item.isArchived = previous }
    }

    /// Delete the dependents first. Do not remove the bytes during a SwiftData
    /// transaction: a failed save must leave the previous file available.
    func deleteLibraryItem(_ item: LibraryItem) throws {
        guard !item.isGone else { return }
        let id = item.id
        let uses = try context.fetch(FetchDescriptor<LibraryUse>()).filter {
            !$0.isGone && $0.item?.id == id
        }
        let old = uses.map { ($0, $0.item, $0.sequence, $0.session) }
        for use in uses {
            use.item = nil
            use.sequence = nil
            use.session = nil
            context.delete(use)
        }
        context.delete(item)
        try save {
            for (use, item, sequence, session) in old {
                use.item = item
                use.sequence = sequence
                use.session = session
            }
        }
        // Unreferenced file hashes are freed on the next launch.
    }

    @discardableResult
    func attachLibraryItem(_ item: LibraryItem, to destination: LibraryDestination) throws -> LibraryUse {
        guard !item.isGone, !item.isArchived, !destination.isGone else { throw LibraryFailure.unavailable }
        if let existing = (item.uses ?? []).first(where: { destination.matches($0) }) { return existing }
        let use = LibraryUse()
        context.insert(use)
        use.item = item
        destination.connect(use)
        try save {
            use.item = nil
            use.sequence = nil
            use.session = nil
        }
        return use
    }

    func detachLibraryUse(_ use: LibraryUse) throws {
        guard !use.isGone else { return }
        let old = (use.item, use.sequence, use.session)
        use.item = nil
        use.sequence = nil
        use.session = nil
        context.delete(use)
        try save {
            (use.item, use.sequence, use.session) = old
        }
    }
}

/// Integration hook for SenseiApp. Call only when the database opened, before
/// the library is used. A failed fetch never triggers disk deletion.
@MainActor
func cleanLibraryAtLaunch(context: ModelContext) async throws {
    let hashes = try SenseiStore(context: context).libraryHashes()
    try await LibraryFiles.current.cleanAtLaunch(keeping: hashes)
}
