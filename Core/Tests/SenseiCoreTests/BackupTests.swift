import Foundation
import Testing

@testable import SenseiCore

private func id(_ n: Int) -> UUID {
  UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

/// Every model, every link and every optional link, each list in id order.
private let sample = BackupContent(
  schoolClasses: [
    .init(id: id(1), name: "2de 4", level: .seconde, track: .gt, schoolYear: "2026-2027", isArchived: false),
    .init(id: id(2), name: "Tle 1", level: .terminale, track: .pro, schoolYear: "2025-2026", isArchived: true),
  ],
  groups: [
    .init(id: id(3), name: "Badminton", schoolYear: "2026-2027", isArchived: false, studentIDs: [id(5), id(6)]),
    .init(id: id(4), name: "Volley", schoolYear: "2026-2027", isArchived: true, studentIDs: []),
  ],
  students: [
    .init(id: id(5), fullName: "Élève A", isArchived: false, schoolClassID: id(1)),
    .init(id: id(6), fullName: "Élève B", isArchived: true, schoolClassID: nil),
  ],
  sequences: [
    .init(
      id: id(7), title: "Séquence 1", activity: "Badminton", objective: "Servir", startDate: day("2026-12-01"),
      schoolClassID: id(1), groupID: nil),
    .init(
      id: id(8), title: "Séquence 2", activity: "Volley", objective: "", startDate: day("2027-03-30"),
      schoolClassID: nil, groupID: id(3)),
  ],
  sessions: [
    .init(id: id(9), date: day("2026-12-01"), isValidated: true, sequenceID: id(7)),
    .init(id: id(10), date: day("2027-03-30"), isValidated: false, sequenceID: id(8)),
  ],
  attendances: [
    .init(id: id(11), status: .absent, forgotKit: false, isManual: true, studentID: id(5), sessionID: id(9)),
    .init(
      id: id(12), status: .exempt, forgotKit: true, isManual: false, isLateAddition: true, studentID: id(6),
      sessionID: id(9)),
  ],
  exemptions: [
    .init(id: id(13), startDate: day("2026-12-01"), endDate: day("2026-12-15"), studentID: id(6)),
    .init(id: id(14), startDate: day("2027-01-05"), endDate: day("2027-01-05"), studentID: id(5)),
  ])

private let createdAt = day("2026-12-28")

private func encoded(_ content: BackupContent) throws -> Data {
  try encodeBackup(content, createdAt: createdAt)
}

/// The sample file with one piece of its text replaced.
private func sampleFile(replacing old: String, with new: String) throws -> Data {
  let text = String(decoding: try encoded(sample), as: UTF8.self)
  try #require(text.contains(old))
  return Data(text.replacing(old, with: new).utf8)
}

@Test func backupRoundTripsUnchanged() throws {
  #expect(try decodeBackup(encoded(sample)) == sample)
  #expect(try decodeBackup(encoded(BackupContent())) == BackupContent())
}

/// The first files of version 1 do not tell which records were late additions.
@Test func olderFileWithoutLateAdditionsIsRead() throws {
  var text = String(decoding: try encoded(sample), as: UTF8.self)
  for value in ["true", "false"] {
    try #require(text.contains(#""isLateAddition":\#(value),"#))
    text = text.replacing(#""isLateAddition":\#(value),"#, with: "")
  }
  var expected = sample
  expected.attendances[1].isLateAddition = false

  #expect(!text.contains("isLateAddition"))
  #expect(try decodeBackup(Data(text.utf8)) == expected)
}

@Test func backupFileHasVersionDateAndContent() throws {
  let text = String(decoding: try encoded(BackupContent()), as: UTF8.self)
  #expect(
    text == #"{"content":{"attendances":[],"exemptions":[],"groups":[],"schoolClasses":[],"#
      + #""sequences":[],"sessions":[],"students":[]},"createdAt":"2026-12-27T23:00:00Z","formatVersion":1}"#)
}

@Test func arrayOrderDoesNotChangeTheFile() throws {
  var shuffled = sample
  shuffled.schoolClasses.reverse()
  shuffled.students.reverse()
  shuffled.sequences.reverse()
  shuffled.sessions.reverse()
  shuffled.attendances.reverse()
  shuffled.groups[0].studentIDs.reverse()
  shuffled.groups.reverse()
  shuffled.exemptions.reverse()

  #expect(shuffled != sample)
  #expect(try encoded(shuffled) == encoded(sample))
}

/// Dates are kept to the whole second, rounded down, so that a date never moves to the next day.
@Test func datesDropFractionsOfASecond() throws {
  var content = sample
  content.sessions[0].date = day("2026-12-02").addingTimeInterval(-0.001)
  let file = try encoded(content)
  let restored = try decodeBackup(file)

  #expect(restored.sessions[0].date == day("2026-12-02").addingTimeInterval(-1))
  #expect(try encoded(restored) == file)
}

@Test(arguments: [
  "abc", "", "{}", "[]",
  #"{"formatVersion":1}"#,
  #"{"formatVersion":"2"}"#,
  #"{"formatVersion":0,"createdAt":"2026-12-28T00:00:00Z","content":{}}"#,
  #"{"formatVersion":-1}"#,
])
func unreadableFileIsCorrupt(_ text: String) {
  #expect(throws: BackupError.corrupt) { try decodeBackup(Data(text.utf8)) }
}

@Test func versionBelowOneIsCorruptEvenWithValidContent() throws {
  let file = try sampleFile(replacing: #""formatVersion":1"#, with: #""formatVersion":0"#)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test(arguments: [
  #"{"formatVersion":3}"#,
  #"{"formatVersion":3,"createdAt":12,"content":{"videos":"new shape"}}"#,
])
func newerFileIsReportedWhateverItsShape(_ text: String) {
  #expect(throws: BackupError.newerVersion(3)) { try decodeBackup(Data(text.utf8)) }
}

@Test(arguments: [
  (#""status":"absent""#, #""status":"late""#),
  (#""level":"seconde""#, #""level":"sixieme""#),
  (#""track":"gt""#, #""track":"techno""#),
  (#""isLateAddition":true"#, #""isLateAddition":"yes""#),
  (#""createdAt":"2026-12-27T23:00:00Z""#, #""createdAt":"yesterday""#),
])
func unknownValueIsCorrupt(old: String, new: String) throws {
  let file = try sampleFile(replacing: old, with: new)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test(
  arguments: [
    { $0.schoolClasses.append($0.schoolClasses[0]) },
    { $0.groups.append($0.groups[0]) },
    { $0.students.append($0.students[0]) },
    { $0.sequences.append($0.sequences[0]) },
    { $0.sessions.append($0.sessions[0]) },
    { $0.attendances.append($0.attendances[0]) },
    { $0.exemptions.append($0.exemptions[0]) },
    { $0.groups[0].studentIDs.append(id(5)) },
  ] as [@Sendable (inout BackupContent) -> Void])
func duplicateIdIsCorrupt(damage: @Sendable (inout BackupContent) -> Void) throws {
  var content = sample
  damage(&content)
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test(
  arguments: [
    { $0.groups[0].studentIDs.append(id(99)) },
    { $0.students[0].schoolClassID = id(99) },
    { $0.sequences[0].schoolClassID = id(99) },
    { $0.sequences[1].groupID = id(99) },
    { $0.sessions[0].sequenceID = id(99) },
    { $0.attendances[0].studentID = id(99) },
    { $0.attendances[0].sessionID = id(99) },
    { $0.exemptions[0].studentID = id(99) },
    // An id of the wrong kind is missing too.
    { $0.exemptions[0].studentID = id(1) },
  ] as [@Sendable (inout BackupContent) -> Void])
func linkToMissingIdIsCorrupt(damage: @Sendable (inout BackupContent) -> Void) throws {
  var content = sample
  damage(&content)
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test(
  arguments: [
    { $0.sequences[0].groupID = id(3) },
    { $0.sequences[0].schoolClassID = nil },
  ] as [@Sendable (inout BackupContent) -> Void])
func sequenceNeedsExactlyOneOwner(damage: @Sendable (inout BackupContent) -> Void) throws {
  var content = sample
  damage(&content)
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test func reversedExemptionIsCorrupt() throws {
  var content = sample
  content.exemptions[0].endDate = day("2026-11-30")
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test func backupDateIsThatOfItsCreation() throws {
  #expect(try decodeBackupFile(encoded(sample)).createdAt == createdAt)
}

/// The content sealed in an envelope has a version of its own, below that of the
/// envelope: a newer one is not a damaged file.
@Test func newerContentInsideAnEnvelopeIsReported() throws {
  let newer = try sampleFile(replacing: #""formatVersion":1"#, with: #""formatVersion":2"#)
  #expect(throws: BackupError.newerVersion(2)) { try decodeBackupFile(newer) }
  #expect(throws: BackupError.newerVersion(2)) {
    try decodeBackupFile(Data(#"{"formatVersion":2,"content":{"videos":[]}}"#.utf8))
  }
}

/// A date is only given for a file that can be restored.
@Test func aFileThatCannotBeRestoredHasNoDate() throws {
  let damaged = try sampleFile(replacing: #""level":"seconde""#, with: #""level":"sixieme""#)
  #expect(throws: BackupError.corrupt) { try decodeBackupFile(damaged) }
  #expect(throws: BackupError.newerVersion(3)) { try decodeBackupFile(Data(#"{"formatVersion":3}"#.utf8)) }
}

private func due(last: Date?, now: Date, hasData: Bool = true) -> Bool {
  backupIsDue(last: last, now: now, hasData: hasData, calendar: paris)
}

@Test func backupIsDueAfterSevenDays() {
  #expect(due(last: day("2026-12-21"), now: day("2026-12-28")))
  #expect(!due(last: day("2026-12-22"), now: day("2026-12-28")))
  #expect(due(last: day("2026-11-01"), now: day("2026-12-28")))
  #expect(!due(last: day("2026-12-28"), now: day("2026-12-28")))
}

@Test func backupAgeCountsCalendarDays() {
  let hour = 3600.0
  // Seven days apart, but less than 7 × 24 hours.
  #expect(due(last: day("2026-12-21") + 23 * hour, now: day("2026-12-28") + hour))
  // Six days apart, but more than 6 × 24 hours.
  #expect(!due(last: day("2026-12-22") + hour, now: day("2026-12-28") + 23 * hour))
  // The clocks go forward on 28 March 2027: this week is one hour short.
  #expect(due(last: day("2027-03-25"), now: day("2027-04-01")))
}

@Test func firstBackupIsDueOnlyWithData() {
  #expect(due(last: nil, now: day("2026-12-28")))
  #expect(!due(last: nil, now: day("2026-12-28"), hasData: false))
  #expect(!due(last: day("2026-11-01"), now: day("2026-12-28"), hasData: false))
}

private func reminder(last: Date?, now: Date, hasData: Bool = true) -> String? {
  backupReminderText(last: last, now: now, hasData: hasData, calendar: paris)
}

@Test func reminderTellsAnOldBackupFromNone() {
  let now = day("2026-12-28")
  let old = "Dernière sauvegarde : il y a 7 jours ou plus"
  #expect(reminder(last: day("2026-12-20"), now: now) == old)
  #expect(reminder(last: day("2026-12-21"), now: now) == old)
  #expect(reminder(last: nil, now: now) == "Aucune sauvegarde pour le moment")
  #expect(reminder(last: day("2026-12-22"), now: now) == nil)
  #expect(reminder(last: nil, now: now, hasData: false) == nil)
}

@Test func fileNameHasTheDayAndNoName() {
  let name = { backupFileName(appName: "Taiiku no Sensei", on: $0, calendar: paris) }
  #expect(name(day("2026-12-28") + 60) == "Taiiku no Sensei 2026-12-28.senseibackup")
  #expect(name(day("2027-01-05")) == "Taiiku no Sensei 2027-01-05.senseibackup")
}

/// Whatever the calendar chosen on the device.
@Test func fileNameIsInTheGregorianCalendar() {
  var buddhist = Calendar(identifier: .buddhist)
  buddhist.timeZone = paris.timeZone
  #expect(
    backupFileName(appName: "Sensei", on: day("2026-12-28"), calendar: buddhist)
      == "Sensei 2026-12-28.senseibackup")
}
