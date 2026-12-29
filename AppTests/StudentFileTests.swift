import Foundation
import SenseiCore
import Testing

@testable import Sensei

/// The file of an import, from the disk to its table. Only fictitious students.
struct StudentFileTests {
    private func problem(_ data: Data, named name: String, maximumSize: Int = maximumStudentFileSize) async throws
        -> StudentFileProblem?
    {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: name)
        try data.write(to: url)
        do {
            _ = try await readStudentFile(at: url, maximumSize: maximumSize)
            return nil
        } catch {
            return StudentFileProblem(reading: error)
        }
    }

    private let list = Data("Nom;Prénom\nÉlève;A\n".utf8)

    @Test func aListIsRead() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).csv")
        try list.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let table = try await readStudentFile(at: url)
        #expect(table.header == ["Nom", "Prénom"])
        #expect(studentNames(in: table, columns: guessNameColumns(table)) == ["Élève A"])
    }

    @Test func aSpreadsheetIsToldApartFromADamagedFile() async throws {
        let zip = Data([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00])
        let old = Data([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1])

        #expect(try await problem(zip, named: "Liste.xlsx") == .spreadsheet)
        // Renamed: the content tells.
        #expect(try await problem(zip, named: "Liste.csv") == .spreadsheet)
        #expect(try await problem(old, named: "Liste.xls") == .spreadsheet)
        #expect(try await problem(Data([0x41, 0x00, 0x42]), named: "Liste.csv") == .unreadable)
        // Some of these files are plain text.
        #expect(try await problem(list, named: "Liste.xls") == nil)
    }

    @Test func theSizeIsLimited() async throws {
        #expect(maximumStudentFileSize == 5_000_000)
        #expect(try await problem(list, named: "Liste.csv", maximumSize: list.count) == nil)
        #expect(try await problem(list, named: "Liste.csv", maximumSize: list.count - 1) == .tooLarge)
        #expect(try await problem(list, named: "Liste.xlsx", maximumSize: list.count - 1) == .spreadsheet)
    }

    @Test func aFileWithTooManyLinesIsToldAsItIs() async throws {
        let lines = Data(String(repeating: "Élève;A\n", count: 5_001).utf8)

        #expect(try await problem(lines, named: "Liste.csv") == .tooManyRows)
        #expect(StudentFileProblem.tooManyRows.message == "Ce fichier est trop grand : il a plus de 5 000 lignes.")
    }

    @Test func anEmptyFileAndAMissingOneAreTold() async throws {
        #expect(try await problem(Data(), named: "Liste.csv") == .empty)
        #expect(try await problem(Data("Nom;Prénom\n".utf8), named: "Liste.csv") == .empty)
        let missing = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).csv")
        await #expect(throws: (any Error).self) { _ = try await readStudentFile(at: missing) }
        #expect(StudentFileProblem(reading: CocoaError(.fileReadNoPermission)) == .unreadable)
    }

    @Test func everyProblemHasItsOwnWords() {
        #expect(StudentFileProblem.spreadsheet.message == "Enregistre d'abord la liste au format CSV.")
        #expect(Set(StudentFileProblem.allCases.map(\.message)).count == StudentFileProblem.allCases.count)
    }
}
