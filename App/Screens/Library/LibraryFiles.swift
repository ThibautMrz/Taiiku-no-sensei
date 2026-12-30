import CryptoKit
import Foundation
import SenseiCore

enum LibraryFailure: LocalizedError, Equatable, Sendable {
    case emptyTitle, invalidAddress, unsupportedFile, oversized, notRegular, mismatchedHash, missingFile, unavailable, unsafeFolder

    var errorDescription: String? {
        switch self {
        case .emptyTitle: "Donne un titre au document."
        case .invalidAddress: "Saisis une adresse HTTP ou HTTPS complète."
        case .unsupportedFile: "Choisis un document Word, PDF ou une vidéo."
        case .oversized: "Un fichier ne peut pas dépasser 500 Mo."
        case .notRegular: "Ce fichier n'est pas un document ordinaire."
        case .mismatchedHash: "Ce n'est pas le fichier attendu. La fiche reste inchangée."
        case .missingFile: "Fichier à remettre."
        case .unavailable: "Cette fiche ou cette séance n'est plus disponible."
        case .unsafeFolder: "Ce dossier n'est pas disponible."
        }
    }
}

extension LibraryKind {
    var libraryLabel: String {
        switch self {
        case .word: "Word"
        case .pdf: "PDF"
        case .video: "Vidéo"
        case .link: "Lien web"
        }
    }

    var librarySymbol: String {
        switch self {
        case .word: "doc.text"
        case .pdf: "doc.richtext"
        case .video: "film"
        case .link: "link"
        }
    }

    static func fileKind(for url: URL) -> LibraryKind? {
        switch url.pathExtension.lowercased() {
        case "doc", "docx": .word
        case "pdf": .pdf
        case "mp4", "mov", "m4v", "avi", "mpeg", "mpg": .video
        default: nil
        }
    }

    var fallbackExtension: String {
        switch self {
        case .word: "docx"
        case .pdf: "pdf"
        case .video: "mp4"
        case .link: "txt"
        }
    }
}

struct LibraryStoredFile: Equatable, Sendable {
    let hash: String
    let name: String
    let byteCount: Int
    let kind: LibraryKind

    fileprivate init(hash: String, name: String, byteCount: Int, kind: LibraryKind) {
        self.hash = hash
        self.name = name
        self.byteCount = byteCount
        self.kind = kind
    }
}

/// A value snapshot, never a SwiftData object passed to the disk actor.
struct LibraryResource: Hashable, Sendable {
    let hash: String
    let byteCount: Int

    var isValid: Bool { isFileHash(hash) && (0...maxLibraryFileBytes).contains(byteCount) }
}

struct LibraryFolderReport: Sendable {
    let count: Int
    let unavailable: Int
    let folder: URL
}

/// Serializes file operations; all hashing and copying is off the UI actor.
/// Filenames from metadata are never used as storage paths. Only verified hashes are.
actor LibraryFiles {
    private let directory: URL
    private let presentationDirectory: URL
    private let chunkSize = 1_048_576
    private var hasStarted = false
    private let manager = FileManager.default

    private static let normal = LibraryFiles(directory: URL.applicationSupportDirectory.appending(path: "Library"))
    #if DEBUG
    private static let demo = LibraryFiles(directory: URL.applicationSupportDirectory.appending(path: "Library-Demo"))
    #endif

    @MainActor static var current: LibraryFiles {
        #if DEBUG
        if DemoData.mode(for: ProcessInfo.processInfo.arguments) != .off { return demo }
        #endif
        return normal
    }

    init(directory: URL) {
        self.directory = directory
        presentationDirectory = directory.appending(path: ".presentation")
    }

    /// Imports a user-selected file, without holding the entire file in memory.
    /// The caller records the returned metadata in SwiftData only after success.
    func ingest(_ source: URL) throws -> LibraryStoredFile {
        guard let kind = LibraryKind.fileKind(for: source) else { throw LibraryFailure.unsupportedFile }
        let resource = try withAccess(to: source) { try install(source, expecting: nil) }
        return LibraryStoredFile(hash: resource.hash, name: source.lastPathComponent,
                                 byteCount: resource.byteCount, kind: kind)
    }

    /// Restores an existing record, not another record. An incorrect file cannot
    /// be installed under the expected hash.
    func relink(_ source: URL, expecting resource: LibraryResource) throws {
        guard resource.isValid else { throw LibraryFailure.mismatchedHash }
        _ = try withAccess(to: source) { try install(source, expecting: resource) }
    }

    func isAvailable(_ resource: LibraryResource) -> Bool {
        guard resource.isValid else { return false }
        let url = directory.appending(path: resource.hash)
        guard let values = try? regularValues(url) else { return false }
        return values.fileSize == resource.byteCount
    }

    /// Make a verified, named local copy for Quick Look or external sharing.
    /// A freshly imported or restored resource may have a hash-only filename.
    func presentationCopy(_ resource: LibraryResource, fileName: String, kind: LibraryKind) throws -> URL {
        hasStarted = true
        guard resource.isValid, kind != .link, isAvailable(resource) else { throw LibraryFailure.missingFile }
        try ensureDirectory(directory)
        try ensureDirectory(presentationDirectory, excludedFromBackup: true)
        let container = presentationDirectory.appending(path: UUID().uuidString)
        try ensureDirectory(container, excludedFromBackup: true)
        let safeName = Self.presentationName(fileName, kind: kind)
        let output = container.appending(path: safeName)
        do {
            let actual = try copyAndHash(directory.appending(path: resource.hash), to: output)
            guard actual == resource else { throw LibraryFailure.mismatchedHash }
            return output
        } catch {
            try? manager.removeItem(at: container)
            throw error
        }
    }

    /// The caller owns a presentation until its preview/share sheet has closed.
    /// Never remove a path provided by the outside world.
    func removePresentation(_ url: URL) {
        let parent = url.deletingLastPathComponent()
        guard parent.deletingLastPathComponent().standardizedFileURL == presentationDirectory.standardizedFileURL,
              UUID(uuidString: parent.lastPathComponent) != nil else { return }
        try? manager.removeItem(at: parent)
    }

    /// A separate folder of resource files. The encrypted backup remains metadata
    /// only. A successful export never changes an existing destination folder.
    func exportFiles(_ resources: Set<LibraryResource>, to parent: URL) throws -> LibraryFolderReport {
        hasStarted = true
        return try withAccess(to: parent) {
            guard try parent.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]).isDirectory == true,
                  try parent.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true
            else { throw LibraryFailure.unsafeFolder }
            let identifier = UUID().uuidString
            let staging = parent.appending(path: ".Taiiku-\(identifier)")
            let destination = parent.appending(path: "Taiiku-Ressources-\(identifier)")
            try manager.createDirectory(at: staging, withIntermediateDirectories: false)
            var committed = false
            defer { if !committed { try? manager.removeItem(at: staging) } }
            var count = 0
            var unavailable = 0
            for resource in uniqueResources(resources) {
                try Task.checkCancellation()
                guard isAvailable(resource) else { unavailable += 1; continue }
                let output = staging.appending(path: resource.hash)
                let actual = try copyAndHash(directory.appending(path: resource.hash), to: output)
                guard actual == resource else { throw LibraryFailure.mismatchedHash }
                count += 1
            }
            try Task.checkCancellation()
            try manager.moveItem(at: staging, to: destination)
            committed = true
            return LibraryFolderReport(count: count, unavailable: unavailable, folder: destination)
        }
    }

    /// Import only hashes referenced by the currently restored data. Each file
    /// is checked independently; successful files remain useable even if others
    /// are missing or damaged. No metadata is created by importing this folder.
    func importFiles(_ resources: Set<LibraryResource>, from folder: URL) throws -> LibraryFolderReport {
        hasStarted = true
        return try withAccess(to: folder) {
            let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard values.isDirectory == true, values.isSymbolicLink != true else { throw LibraryFailure.unsafeFolder }
            var count = 0
            var unavailable = 0
            for resource in uniqueResources(resources) {
                try Task.checkCancellation()
                if isAvailable(resource) {
                    // Verify rather than relying on size alone for an existing file.
                    if (try? copyAndHash(directory.appending(path: resource.hash), to: nil)) == resource {
                        count += 1
                        continue
                    }
                }
                let source = folder.appending(path: resource.hash)
                do {
                    _ = try install(source, expecting: resource)
                    count += 1
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    unavailable += 1
                }
            }
            return LibraryFolderReport(count: count, unavailable: unavailable, folder: folder)
        }
    }

    /// Call once after the database opens successfully and before use of this
    /// actor. A later call will safely do nothing. Orphans after a failed save or
    /// a deletion are collected here, never while a new import awaits its save.
    func cleanAtLaunch(keeping hashes: Set<String>) throws {
        guard !hasStarted else { return }
        hasStarted = true
        try ensureDirectory(directory)
        for url in try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isSymbolicLinkKey]) {
            let name = url.lastPathComponent
            let incoming = name.hasPrefix(".incoming-") && UUID(uuidString: String(name.dropFirst(10))) != nil
            let ownPresentation = name == ".presentation"
            guard (isFileHash(name) && !hashes.contains(name)) || incoming || ownPresentation else { continue }
            // removeItem removes the link itself, never its target.
            try manager.removeItem(at: url)
        }
    }

    private func uniqueResources(_ resources: Set<LibraryResource>) -> [LibraryResource] {
        // A malformed restored duplicate may disagree on size. Never use a
        // hash as a path unless valid; keep one deterministic size per hash.
        var byHash: [String: LibraryResource] = [:]
        for resource in resources.filter(\.isValid).sorted(by: { $0.byteCount < $1.byteCount }) {
            if byHash[resource.hash] == nil { byHash[resource.hash] = resource }
        }
        return byHash.values.sorted { $0.hash < $1.hash }
    }

    private func install(_ source: URL, expecting expected: LibraryResource?) throws -> LibraryResource {
        hasStarted = true
        try ensureDirectory(directory)
        let stage = directory.appending(path: ".incoming-\(UUID().uuidString)")
        defer { try? manager.removeItem(at: stage) }
        let actual = try copyAndHash(source, to: stage)
        if let expected, actual != expected { throw LibraryFailure.mismatchedHash }
        let destination = directory.appending(path: actual.hash)
        if manager.fileExists(atPath: destination.path) {
            // An existing regular file has to be the same bytes. In case of
            // corruption a valid replacement can repair it atomically.
            let values = try regularValues(destination, enforceSize: false)
            if values.fileSize == actual.byteCount, try copyAndHash(destination, to: nil) == actual { return actual }
            _ = try manager.replaceItemAt(destination, withItemAt: stage)
        } else {
            try manager.moveItem(at: stage, to: destination)
        }
        return actual
    }

    private func ensureDirectory(_ url: URL, excludedFromBackup: Bool = false) throws {
        try manager.createDirectory(at: url, withIntermediateDirectories: true)
        var values = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true, values.isSymbolicLink != true else { throw LibraryFailure.unsafeFolder }
        values = URLResourceValues()
        values.isExcludedFromBackup = excludedFromBackup
        var mutableURL = url
        try mutableURL.setResourceValues(values)
    }

    private func regularValues(_ url: URL, enforceSize: Bool = true) throws -> URLResourceValues {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw LibraryFailure.notRegular }
        if enforceSize, let size = values.fileSize, size > maxLibraryFileBytes { throw LibraryFailure.oversized }
        return values
    }

    /// Same bounded loop for imports, exports and integrity checks.
    private func copyAndHash(_ source: URL, to output: URL?) throws -> LibraryResource {
        _ = try regularValues(source)
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        var writer: FileHandle?
        if let output {
            guard manager.createFile(atPath: output.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
            writer = try FileHandle(forWritingTo: output)
        }
        defer { try? writer?.close() }
        var hasher = SHA256()
        var count = 0
        while let chunk = try input.read(upToCount: chunkSize), !chunk.isEmpty {
            try Task.checkCancellation()
            guard chunk.count <= maxLibraryFileBytes - count else { throw LibraryFailure.oversized }
            count += chunk.count
            hasher.update(data: chunk)
            try writer?.write(contentsOf: chunk)
        }
        try writer?.synchronize()
        let hash = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return LibraryResource(hash: hash, byteCount: count)
    }

    private func withAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let started = url.startAccessingSecurityScopedResource()
        defer { if started { url.stopAccessingSecurityScopedResource() } }
        return try body()
    }

    static func presentationName(_ name: String, kind: LibraryKind) -> String {
        // Metadata might have come from an older backup, so never trust it as a
        // relative path. Restrict its extension to the kind and its length.
        let leaf = name.replacingOccurrences(of: "\\", with: "/").split(separator: "/").last.map(String.init) ?? ""
        let original = URL(fileURLWithPath: leaf)
        let extensionValue = LibraryKind.fileKind(for: original) == kind ? original.pathExtension.lowercased() : kind.fallbackExtension
        let stem = original.deletingPathExtension().lastPathComponent
        let safe = String(stem.filter { character in !character.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) } }.prefix(80))
        let clean = safe.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return (clean.isEmpty ? "Document" : clean) + "." + extensionValue
    }
}
