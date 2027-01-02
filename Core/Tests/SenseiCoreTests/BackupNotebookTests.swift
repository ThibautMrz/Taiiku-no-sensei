import Foundation
import Testing

@testable import SenseiCore

private func id(_ number: Int) -> UUID {
  UUID(uuidString: "00000000-0000-0000-0000-" + String(repeating: "0", count: 12 - "\(number)".count) + "\(number)")!
}

/// A class with one sequence of two sessions, 3 and 4.
private func content(_ pages: [BackupContent.NotebookPage]) -> BackupContent {
  let day = SchoolDay(number: 20_261_214)!
  return BackupContent(
    schoolClasses: [
      .init(
        id: id(1), name: "2de 4", level: .seconde, track: .gt, schoolYear: "2026-2027", isArchived: false, colorIndex: 7)
    ],
    sequences: [
      .init(
        id: id(2), title: "", activity: "Badminton", objective: "", startDay: day, schoolClassID: id(1), groupID: nil)
    ],
    sessions: [3, 4].map { .init(id: id($0), day: day, isValidated: false, sequenceID: id(2)) },
    notebookPages: pages)
}

private func page(_ number: Int, of session: Int = 3, _ text: String, _ drawing: [UInt8]? = nil)
  -> BackupContent.NotebookPage
{
  .init(id: id(number), sessionID: id(session), text: text, drawing: drawing.map { Data($0) })
}

private func file(_ content: BackupContent) throws -> BackupFileContent {
  try decodeBackupFile(encodeBackup(content, createdAt: Date(timeIntervalSince1970: 0)))
}

@Test func thePagesAndTheColorsComeBack() throws {
  let content = content([page(10, "Bon début", [0, 255]), page(11, of: 4, "", [1])])
  let file = try file(content)
  #expect(file.content == content)
  #expect(file.lostDrawingCount == 0 && file.duplicateCount == 0)
}

/// Both texts are kept, and the same drawing counts once.
@Test func twoPagesOfASessionBecomeOne() throws {
  let pages = [page(12, "Un", [1]), page(10, "Deux"), page(11, "Un", [1]), page(13, of: 4, "Autre")]
  for list in [pages, pages.reversed()] {
    let file = try file(content(list))
    #expect(file.content.notebookPages == [page(10, "Deux\n\nUn", [1]), page(13, of: 4, "Autre")])
    #expect(file.lostDrawingCount == 0)
  }
}

@Test func aDrawingThatWouldBeLostIsTold() throws {
  let pages = [page(10, "", [1]), page(11, "", [2]), page(12, "", [3]), page(13, "", [2])]
  let file = try file(content(pages))
  #expect(file.content.notebookPages == [page(10, "", [1])])
  #expect(file.lostDrawingCount == 2)
  #expect(lostDrawingText(2).hasPrefix("2 dessins du carnet seront perdus"))
  #expect(lostDrawingText(1).hasPrefix("1 dessin du carnet sera perdu"))
}

/// Otherwise a page would come back that the app refuses to save. Also for a second page
/// of a session, which would be left out.
@Test func aDrawingOverTheLimitIsRefused() throws {
  func page(_ number: Int, bytes: Int) -> BackupContent.NotebookPage {
    .init(id: id(number), sessionID: id(3), text: "", drawing: Data(count: bytes))
  }
  #expect(try file(content([page(10, bytes: maxDrawingBytes)])).content.notebookPages.count == 1)
  for pages in [[page(10, bytes: maxDrawingBytes + 1)], [page(10, bytes: 1), page(11, bytes: maxDrawingBytes + 1)]] {
    #expect(throws: BackupError.drawingTooLarge) { try file(content(pages)) }
  }
}

@Test func aPageWithoutItsSessionOrAnUnknownColorIsRefused() throws {
  #expect(throws: BackupError.corrupt) { try file(content([page(10, of: 9, "Perdue")])) }
  #expect(throws: BackupError.corrupt) { try file(content([page(10, "A"), page(10, of: 4, "B")])) }
  for color in [-1, classColorCount] {
    var wrong = content([])
    wrong.schoolClasses[0].colorIndex = color
    #expect(throws: BackupError.corrupt) { try file(wrong) }
  }
}
