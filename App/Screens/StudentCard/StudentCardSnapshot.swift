import Foundation
import SenseiCore

/// Everything the card of a student shows, as plain values. The sessions of the
/// class and of the groups are together, and only the validated ones count.
struct StudentCardSnapshot: Equatable, Sendable {
    /// What the student did in one sequence.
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

    /// An absence or a forgotten kit.
    struct Event: Identifiable, Equatable, Sendable {
        /// The one of the attendance record.
        let id: UUID
        /// "Absence"
        let text: String
        let isAbsence: Bool
        let activity: String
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
    let year: AttendanceTotals
    /// The most recent first, as the two lists below.
    let sequences: [SequenceTotals]
    let events: [Event]
    let exemptions: [ExemptionPeriod]

    /// One record of a validated session.
    private struct Entry {
        let recordID: UUID
        let day: Date
        let mark: AttendanceMark
        let sequence: TeachingSequence
    }

    @MainActor
    init(student: Student, store: SenseiStore, today: Date) {
        let calendar = store.calendar
        name = student.fullName
        isArchived = student.isArchived
        className = student.schoolClass.map { $0.isArchived ? "\($0.name) (archivée)" : $0.name }
        groupNames = (student.groups ?? [])
            .sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
            .map { $0.isArchived ? "\($0.name) (archivé)" : $0.name }

        let ranges = store.exemptionRanges(of: student)
        let entries = (student.attendances ?? []).compactMap { record -> Entry? in
            guard let session = record.session, session.isValidated, let sequence = session.sequence,
                let mark = store.mark(of: record, in: session, exemptions: ranges)
            else { return nil }
            return Entry(recordID: record.id, day: session.date, mark: mark, sequence: sequence)
        }
        year = Self.totals(of: entries)

        let bySequence = Dictionary(grouping: entries) { $0.sequence.id }
        sequences = bySequence.values.compactMap { $0.first?.sequence }
            .sortedByStart().reversed()
            .map { sequence in
                let totals = sequenceTotalsText(Self.totals(of: bySequence[sequence.id] ?? []))
                let owner = sequence.owner?.name
                let range = dayRange(
                    covering: (sequence.sessions ?? []).map(\.date), calendar: calendar)
                let period = range.map { periodText($0, today: today, calendar: calendar) }
                let periodInWords = range.map { periodWords($0, calendar: calendar) }
                return SequenceTotals(
                    id: sequence.id, activity: sequence.activity,
                    details: [owner, period].compactMap { $0 }.joined(separator: " · "),
                    totals: totals,
                    words: [
                        sequence.activity, owner, periodInWords,
                        totals.replacingOccurrences(of: " · ", with: ", "),
                    ].compactMap { $0 }.joined(separator: ", "))
            }

        events = entries
            // The id keeps the same order for two sessions of one day.
            .sorted { ($0.day, $0.recordID.uuidString) > ($1.day, $1.recordID.uuidString) }
            .compactMap { entry in
                eventText(entry.mark).map { text in
                    Event(
                        id: entry.recordID, text: text, isAbsence: entry.mark.status == .absent,
                        activity: entry.sequence.activity,
                        day: shortDayText(entry.day, today: today, calendar: calendar),
                        spokenDay: fullDayText(entry.day, calendar: calendar))
                }
            }

        exemptions = (student.exemptions ?? [])
            .sorted { ($0.startDate, $0.endDate, $0.id.uuidString) > ($1.startDate, $1.endDate, $1.id.uuidString) }
            .compactMap { exemption in
                DayRange(start: exemption.startDate, end: exemption.endDate).map { range in
                    ExemptionPeriod(
                        id: exemption.id, range: range,
                        text: startingWithCapital(
                            periodText(range, today: today, calendar: calendar)),
                        words: periodWords(range, calendar: calendar))
                }
            }
    }

    private static func totals(of entries: [Entry]) -> AttendanceTotals {
        AttendanceTotals(entries.map { AttendanceEntry(mark: $0.mark, isValidated: true) })
    }
}
