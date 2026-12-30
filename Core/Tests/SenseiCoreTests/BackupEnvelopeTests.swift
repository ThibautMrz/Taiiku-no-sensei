import Foundation
import Testing

@testable import SenseiCore

private let salt = Data(repeating: 1, count: BackupEnvelope.saltSize)
private let keyCheck = Data(repeating: 2, count: BackupEnvelope.keyCheckSize)
private let sealed = Data(repeating: 3, count: 40)
private let envelope = BackupEnvelope(salt: salt, keyCheck: keyCheck, sealed: sealed)

private func file(
  version: String = "2", salt: Data = salt, keyCheck: Data = keyCheck, sealed: String = sealed.base64EncodedString()
) -> Data {
  Data(
    """
    {"formatVersion":\(version),"keyCheck":"\(keyCheck.base64EncodedString())",\
    "salt":"\(salt.base64EncodedString())","sealed":"\(sealed)"}
    """.utf8)
}

@Test func encryptedFileIsReadBack() throws {
  let data = try envelope.encoded()
  #expect(envelope.formatVersion == 2)
  #expect(try backupFileKind(data) == .encrypted(envelope))
  #expect(try backupFileKind(file()) == .encrypted(envelope))
}

/// Only what is needed to open it: no date, no name, no count.
@Test func encryptedFileTellsNothingElse() throws {
  let object = try JSONSerialization.jsonObject(with: envelope.encoded())
  let fields = try #require(object as? [String: Any])
  #expect(Set(fields.keys) == ["formatVersion", "salt", "keyCheck", "sealed"])
}

@Test func fileInClearIsPlain() throws {
  #expect(try backupFileKind(Data(#"{"formatVersion":1}"#.utf8)) == .plain)
  let plain = try encodeBackup(BackupContent(), createdAt: day("2026-12-28"))
  #expect(try backupFileKind(plain) == .plain)
}

@Test func damagedEnvelopeIsCorrupt() throws {
  let whole = try envelope.encoded()
  let damaged = [
    Data(), Data("abc".utf8), whole.dropLast(), whole.prefix(whole.count / 2),
    Data(#"{"formatVersion":2}"#.utf8),
    file(version: "0"), file(version: "\"2\""),
    file(salt: salt.dropLast()), file(salt: salt + [1]),
    file(keyCheck: keyCheck.dropLast()), file(keyCheck: Data()),
    file(sealed: ""), file(sealed: "not base 64!"),
  ]
  for data in damaged {
    #expect(throws: BackupError.corrupt) { try backupFileKind(data) }
  }
}

@Test(arguments: [#"{"formatVersion":4}"#, #"{"formatVersion":4,"salt":12,"videos":[]}"#])
func newerEnvelopeIsReportedWhateverItsShape(_ text: String) {
  #expect(throws: BackupError.newerVersion(4)) { try backupFileKind(Data(text.utf8)) }
}

@Test func plainFileIsDecodedOnceWithItsDate() throws {
  let content = BackupContent(schoolClasses: [
    .init(id: UUID(), name: "2de 4", level: .seconde, track: .gt, schoolYear: "2026-2027", isArchived: false)
  ])
  let file = try decodeBackupFile(encodeBackup(content, createdAt: day("2026-12-28")))
  #expect(file.content == content)
  #expect(file.createdAt == day("2026-12-28"))
}

/// The envelope has to be opened first.
@Test func encryptedFileIsNotDecodedAsPlain() throws {
  let data = try envelope.encoded()
  #expect(throws: BackupError.corrupt) { try decodeBackupFile(data) }
}

@Test func countsAreThoseOfTheLists() {
  let ids = (0..<5).map { _ in UUID() }
  let content = BackupContent(
    schoolClasses: [
      .init(id: ids[0], name: "2de 4", level: .seconde, track: .gt, schoolYear: "2026-2027", isArchived: true)
    ],
    students: ids.map { .init(id: $0, fullName: "Élève A", isArchived: false, schoolClassID: nil) },
    sessions: ids.prefix(2).map { .init(id: $0, day: schoolDay("2026-12-28"), isValidated: false, sequenceID: ids[4]) })
  #expect(
    BackupCounts(content) == BackupCounts(schoolClasses: 1, groups: 0, students: 5, sequences: 0, sessions: 2))
}

@Test func copyTellsWhetherItWasVerified() {
  let text = { backupCopyText(day("2026-12-01"), $0, calendar: paris) }
  #expect(text(.verified) == "Copie du mardi 1er décembre 2026 · Vérifiée")
  #expect(text(.unverified) == "Copie du mardi 1er décembre 2026 · Non vérifiée")
  #expect(text(.restored) == "Données reprises de la copie du mardi 1er décembre 2026")
}
