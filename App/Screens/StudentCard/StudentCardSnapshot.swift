import Foundation
import SenseiCore

/// Everything the card of a student shows, as plain values. The sessions of the
/// class and of the groups are together, and only the validated ones count,
/// without the cancelled ones.
struct StudentCardSnapshot: Equatable, Sendable {
    /// What the student did in one sequence during the school year.
    struct SequenceTotals: Identifiable, Equatable, Sendable {
        let id: UUID
        let activity: String
        /// "2de 4 · du mar. 8 déc. au mar. 12 janv."
        let details: String
        /// "2 absences · 1 oubli"
        let totals: String
        /// All of it, for VoiceOver.
        let words: String
    }

    /// One sequence alone, whatever the school year.
    struct FollowedSequence: Identifiable, Equatable, Sendable {
        let id: UUID
        let activity: String
        /// "2de 4 · du mar. 8 déc. au mar. 12 janv."
        let details: String
        /// The activity and the details, for VoiceOver.
        let words: String
        /// Whether the student has a validated session in it.
        let hasValidatedSession: Bool
        let totals: AttendanceTotals
        /// The most recent first.
        let events: [Event]
    }

    /// A school year before this one.
    struct PastYear: Identifiable, Equatable, Sendable {
        /// "2025-2026"
        let id: String
        /// "1 absence · 1 oubli"
        let totals: String

        /// "Année 2025-2026"
        var title: String { "Année \(id)" }
        var words: String { "\(title), \(spokenList(totals))" }
    }

    /// An absence or a forgotten kit.
    struct Event: Identifiable, Equatable, Sendable {
        /// The one of the attendance record.
        let id: UUID
        /// "Absence"
        let text: String
        let isAbsence: Bool
        let activity: String
        /// "Volley-ball · Séance 3/6"
        let place: String
        /// "mar. 8 déc."
        let day: String
        /// "mardi 8 décembre 2026"
        let spokenDay: String
    }

    struct ExemptionPeriod: Identifiable, Equatable, Sendable {
        let id: UUID
        let range: DayRange
        /// "Du mar. 8 déc. au mar. 22 déc."
        let text: String
        /// "du mardi 8 décembre 2026 au mardi 22 décembre 2026"
        let words: String
    }

    let name: String
    let isArchived: Bool
    let className: String?
    let groupNames: [String]
    /// Of today, "2026-2027". The next three are about it.
    let schoolYear: String
    let year: AttendanceTotals
    /// The most recent first, as all the lists below.
    let sequences: [SequenceTotals]
    let events: [Event]
    let pastYears: [PastYear]
    /// Those with a validated session of the student, and those that the boards show.
    let followed: [FollowedSequence]
    /// The one that the board shows. With a class and a group, that of today, else the
    /// last finished.
    let currentSequenceID: UUID?
    let exemptions: [ExemptionPeriod]

    /// One record of a validated session that is not cancelled.
    private struct Entry {
        let recordID: UUID
        let session: ClassSession
        let mark: AttendanceMark
        let sequence: TeachingSequence
        let schoolYear: String
    }

    /// The sequence to show: the chosen one while it exists, else the current one.
    func sequence(chosen: UUID?) -> FollowedSequence? {
        followed.first { $0.id == chosen } ?? followed.first { $0.id == currentSequenceID }
    }

    @MainActor
    init(student: Student, store: SenseiStore, today: Date) {
        let calendar = store.calendar
        let thisYear = SenseiCore.schoolYear(of: today, calendar: calendar)
        name = student.fullName
        isArchived = student.isArchived
        className = student.schoolClass.map { $0.isArchived ? "\($0.name) (archivée)" : $0.name }
        groupNames = (student.groups ?? [])
            .sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
            .map { $0.isArchived ? "\($0.name) (archivé)" : $0.name }
        schoolYear = thisYear

        let ranges = store.exemptionRanges(of: student)
        let entries = (student.attendances ?? []).compactMap { record -> Entry? in
            guard let session = record.session, session.isValidated, !session.isCancelled,
                let sequence = session.sequence,
                let mark = store.mark(of: record, in: session, exemptions: ranges, isExpected: true)
            else { return nil }
            return Entry(
                recordID: record.id, session: session, mark: mark, sequence: sequence,
                schoolYear: SenseiCore.schoolYear(of: store.date(of: session), calendar: calendar))
        }
        year = store.totals(for: student, in: nil, during: thisYear)
        pastYears = Set(entries.map(\.schoolYear)).filter { $0 < thisYear }.sorted(by: >)
            .map { year in
                PastYear(
                    id: year,
                    totals: sequenceTotalsText(store.totals(for: student, in: nil, during: year)))
            }

        // The one on the board of the class and of each group, unless it is still to come.
        let onBoards = student.owners.compactMap { owner in
            owner.sequences.current(on: today, calendar: calendar)
        }.filter { sequence in
            sequence.days(calendar: calendar).map {
                calendar.compare($0.start, to: today, toGranularity: .day) != .orderedDescending
            } ?? false
        }
        let byID = Dictionary(
            (entries.map(\.sequence) + onBoards).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first })
        let recentFirst = Array(byID.values.sortedByStart().reversed())
        let places = recentFirst.reduce(into: [UUID: String]()) { all, sequence in
            all.merge(sequence.placeTexts) { first, _ in first }
        }

        /// "2de 4" and "du mar. 8 déc. au mar. 12 janv.", or the same to be read aloud.
        func details(of sequence: TeachingSequence, spoken: Bool = false) -> [String] {
            let period = sequence.days(calendar: calendar).map { days in
                spoken
                    ? periodWords(days, calendar: calendar)
                    : periodText(days, today: today, calendar: calendar)
            }
            return [sequence.owner?.name, period].compactMap { $0 }
        }

        func events(of entries: [Entry]) -> [Event] {
            entries
                // The id keeps the same order for two sessions of one day.
                .sorted {
                    ($0.session.day, $0.recordID.uuidString) > ($1.session.day, $1.recordID.uuidString)
                }
                .compactMap { entry in
                    eventText(entry.mark).map { text in
                        let date = store.date(of: entry.session)
                        return Event(
                            id: entry.recordID, text: text, isAbsence: entry.mark.status == .absent,
                            activity: entry.sequence.activity, place: places[entry.session.id] ?? "",
                            day: shortDayText(date, today: today, calendar: calendar),
                            spokenDay: fullDayText(date, calendar: calendar))
                    }
                }
        }

        let entriesOfTheYear = entries.filter { $0.schoolYear == thisYear }
        let sequencesOfTheYear = Set(entriesOfTheYear.map(\.sequence.id))
        self.events = events(of: entriesOfTheYear)
        sequences = recentFirst.filter { sequencesOfTheYear.contains($0.id) }.map { sequence in
            let totals = sequenceTotalsText(
                store.totals(for: student, in: sequence, during: thisYear))
            return SequenceTotals(
                id: sequence.id, activity: sequence.activity,
                details: details(of: sequence).joined(separator: " · "), totals: totals,
                words: ([sequence.activity] + details(of: sequence, spoken: true) + [spokenList(totals)])
                    .joined(separator: ", "))
        }

        followed = recentFirst.map { sequence in
            let ownEntries = entries.filter { $0.sequence.id == sequence.id }
            return FollowedSequence(
                id: sequence.id, activity: sequence.activity,
                details: details(of: sequence).joined(separator: " · "),
                words: ([sequence.activity] + details(of: sequence, spoken: true))
                    .joined(separator: ", "),
                hasValidatedSession: !ownEntries.isEmpty,
                totals: store.totals(for: student, in: sequence), events: events(of: ownEntries))
        }
        // Without any on a board, a sequence of an earlier class.
        currentSequenceID =
            (onBoards.isEmpty ? recentFirst : onBoards).current(on: today, calendar: calendar)?.id

        exemptions = (student.exemptions ?? [])
            .sorted { ($0.startDay, $0.endDay, $0.id.uuidString) > ($1.startDay, $1.endDay, $1.id.uuidString) }
            .compactMap { exemption in
                exemption.range(in: calendar).map { range in
                    ExemptionPeriod(
                        id: exemption.id, range: range,
                        text: startingWithCapital(
                            periodText(range, today: today, calendar: calendar)),
                        words: periodWords(range, calendar: calendar))
                }
            }
    }
}

/// "2 absences · 1 oubli" with commas, to be read aloud.
private func spokenList(_ totals: String) -> String {
    totals.replacingOccurrences(of: " · ", with: ", ")
}

extension Student {
    /// The class and the groups, without the archived ones.
    @MainActor
    var owners: [SequenceOwner] {
        activeOwners(classes: [schoolClass].compactMap { $0 }, groups: groups ?? [])
    }
}

extension TeachingSequence {
    /// From the first session to the last one. Nil without a session.
    func days(calendar: Calendar) -> DayRange? {
        dayRange(covering: (sessions ?? []).map { $0.day.start(in: calendar) }, calendar: calendar)
    }

    /// "Volley-ball · Séance 3/6" for each session, by its id.
    var placeTexts: [UUID: String] {
        let ordered = (sessions ?? []).inOrder()
        let texts = ordered.enumerated().map { index, session in
            (
                session.id,
                sessionPlaceText(activity: activity, number: index + 1, count: ordered.count)
            )
        }
        return Dictionary(texts, uniquingKeysWith: { first, _ in first })
    }
}
