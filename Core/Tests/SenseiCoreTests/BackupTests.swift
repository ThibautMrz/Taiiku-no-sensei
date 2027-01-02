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
      id: id(7), title: "Séquence 1", activity: "Badminton", objective: "Servir", startDay: schoolDay("2026-12-01"),
      schoolClassID: id(1), groupID: nil),
    .init(
      id: id(8), title: "Séquence 2", activity: "Volley", objective: "", startDay: schoolDay("2027-03-30"),
      schoolClassID: nil, groupID: id(3), frameworkID: id(15)),
  ],
  sessions: [
    .init(id: id(9), day: schoolDay("2026-12-01"), isValidated: true, sequenceID: id(7)),
    .init(
      id: id(10), day: schoolDay("2027-03-30"), isValidated: false, sequenceID: id(8), startMinute: 840, durationMinutes: 115,
      place: "Gymnase A", isCancelled: true, objective: "Attaquer", notes: "Apporter le filet",
      report: SessionReport(outcome: .progressing, observations: "Bien", followUp: "Le service", isTidy: true)),
  ],
  attendances: [
    .init(id: id(11), status: .absent, forgotKit: false, isManual: true, studentID: id(5), sessionID: id(9)),
    .init(
      id: id(12), status: .exempt, forgotKit: true, isManual: false, isLateAddition: true, studentID: id(6),
      sessionID: id(9)),
  ],
  exemptions: [
    .init(id: id(13), startDay: schoolDay("2026-12-01"), endDay: schoolDay("2026-12-15"), studentID: id(6)),
    .init(id: id(14), startDay: schoolDay("2027-01-05"), endDay: schoolDay("2027-01-05"), studentID: id(5)),
  ],
  frameworks: [
    .init(
      id: id(15), name: "Volley 2de", activity: "Volley", level: .seconde, track: nil, levelCount: 2,
      isArchived: false,
      criteria: [
        .init(
          id: id(16), name: "Servir", details: "", position: 0, gradeMoment: .final, isRequired: true,
          levels: [
            .init(id: id(17), rank: 1, details: "Au sol", points: 0),
            .init(id: id(18), rank: 2, details: "Dans le terrain", points: 7.5),
          ])
      ])
  ],
  assessments: [
    .init(id: id(19), moment: .diagnostic, day: nil, sequenceID: id(8)),
    .init(id: id(20), moment: .final, day: schoolDay("2027-03-30"), sequenceID: id(8)),
  ],
  results: [
    .init(id: id(21), rank: nil, assessmentID: id(19), criterionID: id(16), studentID: id(5)),
    .init(id: id(22), rank: 2, assessmentID: id(20), criterionID: id(16), studentID: id(5)),
  ],
  grades: [
    .init(
      id: id(23), title: "", day: schoolDay("2027-03-30"), value: 15.5, isCorrection: true, studentID: id(5),
      sequenceID: id(8)),
    .init(
      id: id(24), title: "Exposé", day: schoolDay("2027-01-05"), value: 0, isCorrection: false,
      studentID: id(6), sequenceID: nil),
  ],
  timeSlots: [
    .init(
      id: id(25), weekday: 1, cycle: .every, startMinute: 840, durationMinutes: 115, place: "Gymnase A",
      schoolClassID: id(1), groupID: nil),
    .init(
      id: id(26), weekday: 4, cycle: .b, startMinute: 510, durationMinutes: 55, place: "", schoolClassID: nil,
      groupID: id(3)),
  ],
  breaks: [.init(id: id(27), name: "Noël", startDay: schoolDay("2026-12-19"), endDay: schoolDay("2027-01-03"))],
  weekStarts: [.init(id: id(28), day: schoolDay("2026-08-31"))],
  phases: [
    .init(id: id(29), title: "Échauffement", details: "", durationMinutes: 15, position: 0, sessionID: id(10)),
    .init(id: id(30), title: "Matchs", details: "3 contre 3", durationMinutes: 40, position: 1, sessionID: id(10)),
  ],
  equipment: [.init(id: id(31), name: "Ballons", quantity: 12, isArchived: false)],
  bookings: [.init(id: id(32), quantity: 6, isReady: true, sessionID: id(10), itemID: id(31))],
  teams: [.init(id: id(33), name: "Bleue", position: 0, sessionID: id(10))],
  members: [
    .init(id: id(34), role: "", isPlacedByHand: true, studentID: id(5), sessionID: id(10), teamID: id(33)),
    .init(id: id(35), role: "Arbitre", isPlacedByHand: false, studentID: id(6), sessionID: id(10), teamID: nil),
  ],
  library: [
    .init(
      id: id(36), title: "Ateliers", activity: "Volley", kind: .word, link: "",
      fileHash: String(repeating: "0a", count: 32), fileName: "Ateliers.docx", byteCount: 180_000, isArchived: false),
    .init(
      id: id(37), title: "La manchette", activity: "Volley", kind: .link, link: "https://example.com/video",
      fileHash: "", fileName: "", byteCount: 0, isArchived: true),
  ],
  libraryUses: [
    .init(id: id(38), itemID: id(36), sequenceID: nil, sessionID: id(10)),
    .init(id: id(39), itemID: id(37), sequenceID: id(8), sessionID: nil),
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
    text == #"{"content":{"assessments":[],"attendances":[],"bookings":[],"breaks":[],"equipment":[],"#
      + #""exemptions":[],"frameworks":[],"grades":[],"groups":[],"library":[],"libraryUses":[],"members":[],"notebookPages":[],"phases":[],"results":[],"schoolClasses":[],"#
      + #""sequences":[],"sessions":[],"students":[],"teams":[],"timeSlots":[],"weekStarts":[]},"#
      + #""createdAt":"2026-12-27T23:00:00Z","formatVersion":4}"#)
}

/// Made by version 1.0 of the app: no notebook and no colour.
@Test func aFileOfVersion3IsRead() throws {
  var text = String(decoding: try encoded(sample), as: UTF8.self)
  for (old, new) in [(#""formatVersion":4"#, #""formatVersion":3"#), (#""notebookPages":[],"#, "")] {
    try #require(text.contains(old))
    text = text.replacing(old, with: new)
  }
  #expect(try decodeBackup(Data(text.utf8)) == sample)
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
  shuffled.frameworks[0].criteria[0].levels.reverse()
  shuffled.assessments.reverse()
  shuffled.results.reverse()
  shuffled.grades.reverse()

  #expect(shuffled != sample)
  #expect(try encoded(shuffled) == encoded(sample))
}

/// As written by the first version of the app, in Paris: instants, and no assessment.
private let firstVersionFile = Data(
  """
  {"formatVersion":1,"createdAt":"2026-12-27T23:00:00Z","content":{
  "schoolClasses":[{"id":"\(id(1))","name":"2de 4","level":"seconde","track":"gt","schoolYear":"2026-2027",
  "isArchived":false}],
  "groups":[],"students":[{"id":"\(id(5))","fullName":"Élève A","isArchived":false,"schoolClassID":"\(id(1))"}],
  "sequences":[{"id":"\(id(7))","title":"","activity":"Badminton","objective":"",
  "startDate":"2026-08-31T22:00:00Z","schoolClassID":"\(id(1))"}],
  "sessions":[{"id":"\(id(9))","date":"2026-08-31T22:00:00Z","isValidated":true,"sequenceID":"\(id(7))"}],
  "attendances":[],"exemptions":[{"id":"\(id(13))","startDate":"2026-11-30T23:00:00Z",
  "endDate":"2026-12-14T23:00:00Z","studentID":"\(id(5))"}]}}
  """.utf8)

/// Wherever it is opened.
@Test(arguments: ["Europe/Paris", "America/New_York", "Asia/Tokyo", "Pacific/Auckland", "GMT"])
func firstVersionGivesTheDaysOfParis(_ zone: String) throws {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: zone))
  let content = try decodeBackup(firstVersionFile, calendar: calendar)
  #expect(content.sessions.map(\.day) == [schoolDay("2026-09-01")])
  #expect(content.sequences.map(\.startDay) == [schoolDay("2026-09-01")])
  #expect(content.exemptions.map(\.startDay) == [schoolDay("2026-12-01")])
  #expect(content.exemptions.map(\.endDay) == [schoolDay("2026-12-15")])
  #expect(content.frameworks.isEmpty && content.results.isEmpty)
  #expect(content.sessions.allSatisfy { $0.startMinute == nil && $0.place.isEmpty && !$0.isCancelled })
}

@Test func daysAreWrittenWithoutATimeZone() throws {
  let text = String(decoding: try encoded(sample), as: UTF8.self)
  #expect(text.contains(#""date":"2026-12-01""#))
  #expect(text.components(separatedBy: "T").filter { $0.hasSuffix("-27") }.count == 1)
}

// MARK: Duplicates

private func record(
  _ number: Int, _ status: AttendanceStatus, kit: Bool = false, manual: Bool = true, late: Bool = false
) -> BackupContent.Attendance {
  .init(
    id: id(number), status: status, forgotKit: kit, isManual: manual, isLateAddition: late, studentID: id(5),
    sessionID: id(9))
}

/// Of two marks of one student in one session, the second one is kept.
@Test(arguments: [
  (record(31, .absent, manual: false), record(32, .present)),
  (record(31, .present), record(32, .absent)),
  (record(31, .exempt), record(32, .absent)),
  (record(31, .present), record(32, .exempt)),
  (record(31, .present), record(32, .present, kit: true)),
  (record(31, .absent, late: true), record(32, .absent)),
  (record(32, .absent), record(31, .absent)),
])
func oneMarkIsKeptWhateverTheOrder(lost: BackupContent.Attendance, kept: BackupContent.Attendance) throws {
  for pair in [[lost, kept], [kept, lost]] {
    var content = sample
    content.attendances = pair + [sample.attendances[1]]
    let file = try decodeBackupFile(encoded(content))
    #expect(Set(file.content.attendances.map(\.id)) == [kept.id, id(12)])
    #expect(file.duplicateCount == 1)
  }
}

@Test func oneResultIsKeptAndALevelComesFirst() throws {
  var content = sample
  content.results.append(
    .init(id: id(20), rank: nil, assessmentID: id(20), criterionID: id(16), studentID: id(5)))
  let file = try decodeBackupFile(encoded(content))
  #expect(file.content == sample)
  #expect(file.duplicateCount == 1)
}

/// The results of the assessment left out go to the one kept.
@Test func oneAssessmentIsKeptForEachMoment() throws {
  for ids in [(40, 41), (41, 40)] {
    var content = sample
    content.assessments = [
      .init(id: id(ids.0), moment: .final, day: nil, sequenceID: id(8)),
      .init(id: id(ids.1), moment: .final, day: schoolDay("2027-03-30"), sequenceID: id(8)),
      .init(id: id(42), moment: .diagnostic, day: nil, sequenceID: id(8)),
    ]
    content.results = [
      .init(id: id(50), rank: 1, assessmentID: id(ids.0), criterionID: id(16), studentID: id(5)),
      .init(id: id(51), rank: nil, assessmentID: id(ids.1), criterionID: id(16), studentID: id(5)),
      .init(id: id(52), rank: 2, assessmentID: id(ids.0), criterionID: id(16), studentID: id(6)),
    ]
    let file = try decodeBackupFile(encoded(content))
    #expect(Set(file.content.assessments.map(\.id)) == [id(ids.1), id(42)])
    #expect(Set(file.content.results.map(\.id)) == [id(50), id(52)])
    #expect(file.content.results.allSatisfy { $0.assessmentID == id(ids.1) })
    #expect(file.duplicateCount == 2)
  }
}

@Test func theLatestCorrectionIsKept() throws {
  var content = sample
  let old = BackupContent.Grade(
    id: id(1), title: "", day: schoolDay("2027-03-29"), value: 8, isCorrection: true, studentID: id(5),
    sequenceID: id(8))
  // Not a correction: it stays, even on the same day.
  var simple = old
  simple.id = id(2)
  simple.isCorrection = false
  content.grades += [old, simple]
  let file = try decodeBackupFile(encoded(content))
  #expect(Set(file.content.grades.map(\.id)) == [id(2), id(23), id(24)])
  #expect(file.duplicateCount == 1)
}

/// Nothing says which value is right: the file is refused before any change.
@Test(
  arguments: [
    { $0.results[1].rank = 3 },
    { $0.results[1].rank = 0 },
    { $0.frameworks[0].criteria[0].levels.remove(at: 1) },
    { $0.sequences[1].frameworkID = nil },
    {
      $0.frameworks.append(
        .init(
          id: id(60), name: "Autre", activity: "Volley", level: nil, track: nil, levelCount: 4, isArchived: false,
          criteria: []))
      $0.sequences[1].frameworkID = id(60)
    },
    { $0.frameworks[0].levelCount = 1 },
    { $0.frameworks[0].levelCount = 7 },
    { $0.frameworks[0].criteria[0].levels[0].rank = 2 },
    { $0.frameworks[0].criteria[0].levels[0].rank = 0 },
    { $0.frameworks[0].criteria[0].levels[0].points = -1 },
    { $0.grades[0].value = 20.5 },
    { $0.grades[0].value = -1 },
    { $0.grades[0].sequenceID = nil },
  ] as [@Sendable (inout BackupContent) -> Void])
func assessmentThatBreaksARuleIsCorrupt(damage: @Sendable (inout BackupContent) -> Void) throws {
  var content = sample
  damage(&content)
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test(
  arguments: [
    { $0.timeSlots.append($0.timeSlots[0]) },
    { $0.breaks.append($0.breaks[0]) },
    { $0.weekStarts.append($0.weekStarts[0]) },
    { $0.phases.append($0.phases[0]) },
    { $0.equipment.append($0.equipment[0]) },
    { $0.bookings.append($0.bookings[0]) },
    { $0.timeSlots[0].groupID = id(3) },
    { $0.timeSlots[0].schoolClassID = nil },
    { $0.timeSlots[1].groupID = id(99) },
    { $0.timeSlots[0].weekday = 8 },
    { $0.timeSlots[0].startMinute = 1400 },
    { $0.breaks[0].endDay = schoolDay("2026-12-01") },
    { $0.phases[0].sessionID = id(99) },
    { $0.phases[0].durationMinutes = -1 },
    { $0.equipment[0].quantity = -1 },
    { $0.bookings[0].quantity = 0 },
    { $0.bookings[0].sessionID = id(99) },
    { $0.bookings[0].itemID = id(99) },
    { $0.sessions[1].durationMinutes = nil },
    { $0.sessions[1].startMinute = -5 },
    { $0.teams.append($0.teams[0]) },
    { $0.library[0].fileHash = "../../" + String(repeating: "a", count: 58) },
    { $0.library[0].fileHash = "" },
    { $0.library[1].link = "file:///etc" },
    { $0.library[1].link = "https:" },
    { $0.library[1].link = "https:page" },
    { $0.library[1].link = "https:///page" },
    { $0.library[0].byteCount = -1 },
    { $0.library[0].byteCount = maxLibraryFileBytes + 1 },
    { $0.library.append($0.library[0]) },
    { $0.libraryUses[0].itemID = id(99) },
    { $0.libraryUses[0].sessionID = nil },
    { $0.libraryUses[0].sequenceID = id(8) },
    { $0.libraryUses[1].sequenceID = id(99) },
    { $0.teams[0].sessionID = id(99) },
    { $0.members[1].id = id(34) },
    { $0.members[0].studentID = id(99) },
    { $0.members[0].teamID = id(99) },
    { $0.members[0].sessionID = id(9) },
  ] as [@Sendable (inout BackupContent) -> Void])
func planningThatBreaksARuleIsCorrupt(damage: @Sendable (inout BackupContent) -> Void) throws {
  var content = sample
  damage(&content)
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test func theLargerBookingIsKept() throws {
  var content = sample
  content.bookings.append(.init(id: id(1), quantity: 4, isReady: false, sessionID: id(10), itemID: id(31)))
  let file = try decodeBackupFile(encoded(content))
  #expect(file.content == sample)
  #expect(file.duplicateCount == 1)
}

@Test func aStudentIsInOneTeamOfASession() throws {
  var content = sample
  content.members.append(
    .init(id: id(1), role: "", isPlacedByHand: false, studentID: id(5), sessionID: id(10), teamID: id(33)))
  #expect(try decodeBackupFile(encoded(content)).content == sample)
}

@Test func nothingIsLeftOutWithoutDuplicates() throws {
  #expect(try decodeBackupFile(encoded(sample)).duplicateCount == 0)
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
  let file = try sampleFile(replacing: #""formatVersion":4"#, with: #""formatVersion":0"#)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test(arguments: [
  #"{"formatVersion":5}"#,
  #"{"formatVersion":5,"createdAt":12,"content":{"videos":"new shape"}}"#,
])
func newerFileIsReportedWhateverItsShape(_ text: String) {
  #expect(throws: BackupError.newerVersion(5)) { try decodeBackup(Data(text.utf8)) }
}

@Test(arguments: [
  (#""status":"absent""#, #""status":"late""#),
  (#""level":"seconde""#, #""level":"sixieme""#),
  (#""track":"gt""#, #""track":"techno""#),
  (#""moment":"final""#, #""moment":"end""#),
  (#""date":"2026-12-01""#, #""date":"2026-02-30""#),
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
    { $0.frameworks.append($0.frameworks[0]) },
    { $0.frameworks[0].criteria.append($0.frameworks[0].criteria[0]) },
    { $0.frameworks[0].criteria[0].levels.append($0.frameworks[0].criteria[0].levels[0]) },
    { $0.assessments.append($0.assessments[0]) },
    { $0.results.append($0.results[0]) },
    { $0.grades.append($0.grades[0]) },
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
    { $0.sequences[1].frameworkID = id(99) },
    { $0.assessments[0].sequenceID = id(99) },
    { $0.results[0].assessmentID = id(99) },
    { $0.results[0].criterionID = id(99) },
    { $0.results[0].studentID = id(99) },
    { $0.grades[0].studentID = id(99) },
    { $0.grades[0].sequenceID = id(99) },
    // An id of the wrong kind is missing too.
    { $0.exemptions[0].studentID = id(1) },
  ] as [@Sendable (inout BackupContent) -> Void])
func linkToMissingIdIsCorrupt(damage: @Sendable (inout BackupContent) -> Void) throws {
  var content = sample
  damage(&content)
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

/// Such numbers would stop the app at the first sum.
@Test(
  arguments: [
    { $0.sessions[1].durationMinutes = .max },
    { $0.timeSlots = [
      .init(id: id(80), weekday: 1, cycle: .every, startMinute: 480, durationMinutes: .max, place: "", schoolClassID: id(1), groupID: nil)
    ] },
    { $0.phases = [
      .init(id: id(81), title: "", details: "", durationMinutes: .max, position: 0, sessionID: id(9))
    ] },
    { $0.equipment = [.init(id: id(82), name: "", quantity: .max, isArchived: false)] },
    {
      $0.equipment = [.init(id: id(82), name: "", quantity: 1, isArchived: false)]
      $0.bookings = [.init(id: id(83), quantity: .max, isReady: false, sessionID: id(9), itemID: id(82))]
    },
  ] as [@Sendable (inout BackupContent) -> Void])
func hugeNumbersAreCorrupt(damage: @Sendable (inout BackupContent) -> Void) throws {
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
  content.exemptions[0].endDay = schoolDay("2026-11-30")
  let file = try encoded(content)
  #expect(throws: BackupError.corrupt) { try decodeBackup(file) }
}

@Test func backupDateIsThatOfItsCreation() throws {
  #expect(try decodeBackupFile(encoded(sample)).createdAt == createdAt)
}

/// The content sealed in an envelope has a version of its own, below that of the
/// envelope: a newer one is not a damaged file.
@Test func newerContentInsideAnEnvelopeIsReported() throws {
  let newer = try sampleFile(replacing: #""formatVersion":4"#, with: #""formatVersion":5"#)
  #expect(throws: BackupError.newerVersion(5)) { try decodeBackupFile(newer) }
}

/// A date is only given for a file that can be restored.
@Test func aFileThatCannotBeRestoredHasNoDate() throws {
  let damaged = try sampleFile(replacing: #""level":"seconde""#, with: #""level":"sixieme""#)
  #expect(throws: BackupError.corrupt) { try decodeBackupFile(damaged) }
  #expect(throws: BackupError.newerVersion(5)) { try decodeBackupFile(Data(#"{"formatVersion":5}"#.utf8)) }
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

/// In a file made elsewhere, a sequence and a session can have the same id.
@Test func aSequenceAndASessionWithOneIdKeepTheirLinks() throws {
  var content = sample
  content.sessions.append(.init(id: id(8), day: schoolDay("2027-04-06"), isValidated: false, sequenceID: id(8)))
  content.libraryUses = [
    .init(id: id(70), itemID: id(36), sequenceID: id(8), sessionID: nil),
    .init(id: id(71), itemID: id(36), sequenceID: nil, sessionID: id(8)),
    .init(id: id(72), itemID: id(36), sequenceID: nil, sessionID: id(8)),
  ]
  let file = try decodeBackupFile(encoded(content))
  #expect(file.content.libraryUses.map(\.id) == [id(70), id(71)])
  #expect(file.duplicateCount == 1)
}

@Test func webAddressesHaveAHost() {
  #expect(isWebAddress("https://example.com/video?v=1") && isWebAddress("HTTP://example.com"))
  #expect(!isWebAddress("example.com") && !isWebAddress("") && !isWebAddress("ftp://example.com"))
}
