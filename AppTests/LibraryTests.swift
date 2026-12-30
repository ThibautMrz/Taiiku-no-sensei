import Foundation
import PDFKit
import SenseiCore
import SwiftData
import Testing
import UIKit

@testable import Sensei

@MainActor
struct LibraryTests {
    private struct SaveFailure: Error {}

    private func testFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        return folder
    }

    private func makePDF(in folder: URL, name: String = "Exercice.pdf") throws -> URL {
        let url = folder.appending(path: name)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 200))
        try renderer.writePDF(to: url) { context in
            context.beginPage()
            let text = "Exercice fictif" as NSString
            text.draw(at: CGPoint(x: 20, y: 20), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
        }
        return url
    }

    @Test func oneLocalFileSurvivesWhileAnyRecordUsesIt() async throws {
        let root = try testFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = try makePDF(in: root)
        let directory = root.appending(path: "Library")
        let disk = LibraryFiles(directory: directory)
        let first = try await disk.ingest(source)
        let again = try await disk.ingest(source)
        #expect(first == again)
        #expect(isFileHash(first.hash))
        let canonical = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter(isFileHash)
        #expect(canonical == [first.hash])

        let database = try TestDatabase()
        let store = database.store
        let a = try store.addLibraryFile(first, title: "Exercice A", activity: "Badminton")
        let b = try store.addLibraryFile(again, title: "Exercice B", activity: "Volley")
        let resource = try #require(b.libraryResource)
        try store.deleteLibraryItem(a)
        let nextLaunch = LibraryFiles(directory: directory)
        try await nextLaunch.cleanAtLaunch(keeping: store.libraryHashes())
        #expect(await nextLaunch.isAvailable(resource))

        let local = try await nextLaunch.presentationCopy(resource, fileName: b.fileName, kind: .pdf)
        #expect(local.pathExtension == "pdf")
        #expect(PDFDocument(url: local)?.pageCount == 1)
        await nextLaunch.removePresentation(local)
        #expect(!FileManager.default.fileExists(atPath: local.path))
        // Releasing an arbitrary canonical URL must never erase the real file.
        await nextLaunch.removePresentation(directory.appending(path: first.hash))
        #expect(await nextLaunch.isAvailable(resource))
        let canonicalDirectory = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(canonicalDirectory.isExcludedFromBackup != true)
        let temporaryDirectory = try directory.appending(path: ".presentation").resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(temporaryDirectory.isExcludedFromBackup == true)
        try store.deleteLibraryItem(b)
        let finalLaunch = LibraryFiles(directory: directory)
        try await finalLaunch.cleanAtLaunch(keeping: store.libraryHashes())
        #expect(!(await finalLaunch.isAvailable(resource)))
    }

    @Test func metadataRestoreAndFolderRelinkDoNotCreateRecords() async throws {
        let root = try testFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let original = LibraryFiles(directory: root.appending(path: "Original"))
        let file = try await original.ingest(makePDF(in: root))
        let first = try TestDatabase()
        let item = try first.store.addLibraryFile(file, title: "Document fictif", activity: "Danse")
        let resource = try #require(item.libraryResource)
        let owner = first.schoolClass("2de A")
        let sequence = try first.sequence("Danse", owner: .schoolClass(owner), dates: [first.day(10, 5)])
        _ = try first.store.attachLibraryItem(item, to: .sequence(sequence))
        let backup = try BackupService(context: first.context).content()

        let second = try TestDatabase()
        try BackupService(context: second.context).restore(backup)
        let newDisk = LibraryFiles(directory: root.appending(path: "Restored"))
        #expect(!(await newDisk.isAvailable(resource)))
        let export = try await original.exportFiles(first.store.libraryResources(), to: root)
        #expect(export.count == 1 && export.unavailable == 0)
        let imported = try await newDisk.importFiles(second.store.libraryResources(), from: export.folder)
        #expect(imported.count == 1 && imported.unavailable == 0)
        #expect(await newDisk.isAvailable(resource))
        #expect(try second.context.fetchCount(FetchDescriptor<Sensei.LibraryItem>()) == 1)
        #expect(try second.context.fetchCount(FetchDescriptor<LibraryUse>()) == 1)
        let local = try await newDisk.presentationCopy(resource, fileName: item.fileName, kind: .pdf)
        #expect(PDFDocument(url: local)?.pageCount == 1)
    }

    @Test func wrongFileCannotRestoreExpectedHashAndUnsafeNamesAreContained() async throws {
        let root = try testFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = LibraryFiles(directory: root.appending(path: "Library"))
        let original = try await disk.ingest(makePDF(in: root))
        let wrong = root.appending(path: "Wrong.pdf")
        try Data("not the same file".utf8).write(to: wrong)
        let resource = LibraryResource(hash: original.hash, byteCount: original.byteCount)
        let restored = LibraryFiles(directory: root.appending(path: "Other"))
        do {
            try await restored.relink(wrong, expecting: resource)
            Issue.record("Un fichier différent a été accepté.")
        } catch { #expect(error as? LibraryFailure == .mismatchedHash) }
        #expect(!(await restored.isAvailable(resource)))
        try await restored.relink(root.appending(path: "Exercice.pdf"), expecting: resource)
        #expect(await restored.isAvailable(resource))
        let preview = try await restored.presentationCopy(resource, fileName: "../../ailleurs\\Exercice.exe", kind: .pdf)
        #expect(preview.lastPathComponent == "Exercice.pdf")
        #expect(PDFDocument(url: preview)?.pageCount == 1)
    }

    @Test func oversizedFileAndDirectoryAreRefusedBeforeCopy() async throws {
        let root = try testFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = LibraryFiles(directory: root.appending(path: "Library"))
        let large = root.appending(path: "Large.pdf")
        #expect(FileManager.default.createFile(atPath: large.path, contents: nil))
        let writer = try FileHandle(forWritingTo: large)
        try writer.truncate(atOffset: UInt64(maxLibraryFileBytes) + 1)
        try writer.close()
        do {
            _ = try await disk.ingest(large)
            Issue.record("Un fichier trop grand a été accepté.")
        } catch { #expect(error as? LibraryFailure == .oversized) }
        let directory = root.appending(path: "Dossier.pdf")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        do {
            _ = try await disk.ingest(directory)
            Issue.record("Un dossier a été accepté comme fichier.")
        } catch { #expect(error as? LibraryFailure == .notRegular) }
        let unsupported = root.appending(path: "Script.sh")
        try Data("example".utf8).write(to: unsupported)
        do {
            _ = try await disk.ingest(unsupported)
            Issue.record("Un type non pris en charge a été accepté.")
        } catch { #expect(error as? LibraryFailure == .unsupportedFile) }
    }

    @Test func failedSaveLeavesNoRecordAndTheOrphanIsCleanedOnNextLaunch() async throws {
        let root = try testFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Library")
        let disk = LibraryFiles(directory: directory)
        let file = try await disk.ingest(makePDF(in: root))
        let database = try TestDatabase()
        let failing = SenseiStore(context: database.context) { _ in throw SaveFailure() }
        #expect(throws: SaveFailure.self) {
            try failing.addLibraryFile(file, title: "Fiche fictive", activity: "")
        }
        #expect(try database.context.fetchCount(FetchDescriptor<Sensei.LibraryItem>()) == 0)
        let resource = LibraryResource(hash: file.hash, byteCount: file.byteCount)
        #expect(await disk.isAvailable(resource))
        let nextLaunch = LibraryFiles(directory: directory)
        try await nextLaunch.cleanAtLaunch(keeping: database.store.libraryHashes())
        #expect(!(await nextLaunch.isAvailable(resource)))
    }

    @Test func systemErrorTextDoesNotExposePathsAndRecognizesFullDisk() {
        let path = "/private/fictitious/path"
        let plain = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError,
                            userInfo: [NSLocalizedDescriptionKey: path])
        #expect(LibraryNotice(plain).message == "L'enregistrement a échoué. Réessaie.")
        let noSpace = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC), userInfo: nil)
        let wrapped = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError,
                              userInfo: [NSUnderlyingErrorKey: noSpace, NSLocalizedDescriptionKey: path])
        #expect(LibraryNotice(wrapped).message.contains("Libère de l'espace"))
        #expect(!LibraryNotice(wrapped).message.contains(path))
    }

    @Test func linkValidationAndOneLinkPerDestinationWithRollback() throws {
        let database = try TestDatabase()
        let store = database.store
        #expect(throws: LibraryFailure.invalidAddress) {
            try store.addLibraryLink(title: "Invalid", activity: "", address: "https:relative")
        }
        let item = try store.addLibraryLink(title: "Lien fictif", activity: "", address: "https://example.invalid/video")
        let owner = database.schoolClass("2de A")
        let sequence = try database.sequence("Danse", owner: .schoolClass(owner), dates: [database.day(10, 5)])
        let session = try #require(sequence.sessions?.first)
        let a = try store.attachLibraryItem(item, to: .sequence(sequence))
        let again = try store.attachLibraryItem(item, to: .sequence(sequence))
        #expect(a.id == again.id)
        let b = try store.attachLibraryItem(item, to: .session(session))
        #expect(a.id != b.id)
        #expect(try database.context.fetchCount(FetchDescriptor<LibraryUse>()) == 2)

        let failing = SenseiStore(context: database.context) { _ in throw SaveFailure() }
        #expect(throws: SaveFailure.self) { try failing.deleteLibraryItem(item) }
        #expect(!item.isGone)
        #expect(try database.context.fetchCount(FetchDescriptor<LibraryUse>()) == 2)
        #expect(a.item?.id == item.id && a.sequence?.id == sequence.id)
        #expect(b.item?.id == item.id && b.session?.id == session.id)
        try store.detachLibraryUse(b)
        #expect(try database.context.fetchCount(FetchDescriptor<LibraryUse>()) == 1)
        #expect(try database.context.fetchCount(FetchDescriptor<Sensei.LibraryItem>()) == 1)
    }
}
