import Foundation
import SenseiCore

/// The sessions of the timetable, written for the screen. Made once per change, and
/// free of any model.
struct PlanningSnapshot {
    struct Entry: Identifiable, Equatable {
        let id: UUID
        let sequenceID: UUID
        let ownerID: UUID
        let day: SchoolDay
        /// "14 h – 15 h 55", or that the hours are missing.
        let time: String
        let ownerName: String
        let isGroup: Bool
        let activity: String
        /// From 1.
        let number: Int
        let count: Int
        let place: String
        let isCancelled: Bool
        let isValidated: Bool
        /// The break that came over it, as "Vacances de Noël". Nil when it is cancelled.
        let breakName: String?
        /// What falls at the same hours, one sentence each.
        let conflicts: [String]

        /// "2de 4 · Athlétisme"
        var title: String { "\(ownerName) · \(activity)" }

        var words: String {
            [
                time, ownerName, activity, "séance \(number) sur \(count)", place.isEmpty ? nil : place,
                isCancelled ? "annulée" : nil, isValidated ? "validée" : nil, breakName.map { "pendant un jour sans cours : \($0)" },
            ].compactMap { $0 }.joined(separator: ", ") + conflicts.map { ". \($0)" }.joined()
        }
    }

    /// By day, each in the order of the hours.
    let entries: [SchoolDay: [Entry]]
    private let breaks: [(name: String, days: ClosedRange<SchoolDay>)]
    let letters: WeekLetters
    let hasOwner: Bool

    @MainActor
    init(classes: [SchoolClass], groups: [StudentGroup], breaks: [SchoolBreak], letters: WeekLetters) {
        let owners = activeOwners(classes: classes, groups: groups)
        hasOwner = !owners.isEmpty
        self.letters = letters
        let pauses = breaks.filter { !$0.isGone }.compactMap { item in item.days.map { (name: item.name, days: $0) } }
        self.breaks = pauses

        var lines: [SchoolDay: [Line]] = [:]
        for owner in owners {
            let studentIDs = Set(owner.students.filter { !$0.isArchived }.map(\.id))
            for sequence in owner.sequences where !sequence.isGone {
                let sessions = (sequence.sessions ?? []).filter { !$0.isGone }.inOrder()
                for (index, session) in sessions.enumerated() {
                    lines[session.day, default: []].append(
                        Line(
                            owner: owner, sequence: sequence, session: session, number: index + 1,
                            count: sessions.count, studentIDs: studentIDs))
                }
            }
        }
        entries = lines.mapValues { lines in
            let compared = lines.map(\.compared)
            let names = Dictionary(lines.map { ($0.session.id, $0.owner.name) }, uniquingKeysWith: { first, _ in first })
            let pause = lines.first.flatMap { Self.breakName(on: $0.session.day, in: pauses) }
            return lines.sorted { $0.isBefore($1) }
                .map { Entry($0, breakName: pause, compared: compared, names: names) }
        }
    }

    func entries(on day: SchoolDay) -> [Entry] { entries[day] ?? [] }

    /// "Vacances de Noël". Nil on a day of lessons.
    func breakName(on day: SchoolDay) -> String? { Self.breakName(on: day, in: breaks) }

    private static func breakName(
        on day: SchoolDay, in breaks: [(name: String, days: ClosedRange<SchoolDay>)]
    ) -> String? {
        breaks.first { $0.days.contains(day) }.map { $0.name.isEmpty ? "Sans cours" : $0.name }
    }

    /// The days to show for the week of `day`.
    func week(of day: SchoolDay) -> [SchoolDay] {
        planningWeek(of: day, used: Set(entries.keys))
    }
}

/// A session with what is needed to write it.
private struct Line {
    let owner: SequenceOwner
    let sequence: TeachingSequence
    let session: ClassSession
    let number: Int
    let count: Int
    let studentIDs: Set<UUID>

    var compared: TimetableEntry {
        TimetableEntry(
            id: session.id, day: session.day, time: session.time, place: session.place, ownerID: owner.id,
            studentIDs: studentIDs, isCancelled: session.isCancelled)
    }

    func isBefore(_ other: Line) -> Bool {
        (session.startMinute ?? .max, owner.name, session.id.uuidString)
            < (other.session.startMinute ?? .max, other.owner.name, other.session.id.uuidString)
    }
}

extension PlanningSnapshot.Entry {
    fileprivate init(_ line: Line, breakName: String?, compared: [TimetableEntry], names: [UUID: String]) {
        id = line.session.id
        sequenceID = line.sequence.id
        ownerID = line.owner.id
        day = line.session.day
        time = lessonTimeText(line.session.time)
        ownerName = line.owner.name
        isGroup = line.owner.isGroup
        activity = line.sequence.activity
        number = line.number
        count = line.count
        place = line.session.place
        isCancelled = line.session.isCancelled
        isValidated = line.session.isValidated
        self.breakName = line.session.isCancelled ? nil : breakName
        conflicts = SenseiCore.conflicts(of: line.compared, with: compared).map { conflictText($0, names: names) }
    }
}
