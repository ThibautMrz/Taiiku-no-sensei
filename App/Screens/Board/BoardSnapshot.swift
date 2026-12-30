import Foundation
import SenseiCore

/// Everything the attendance board shows, as plain values. It is built once per
/// change and reads each record once, so that the cells never search the data.
struct BoardSnapshot: Equatable, Sendable {
    /// One column.
    struct Session: Identifiable, Equatable, Sendable {
        let id: UUID
        /// Place in the sequence, from 1.
        let number: Int
        /// "08/12"
        let day: String
        /// "mar. 8 déc."
        let fullDay: String
        /// "8 décembre"
        let spokenDay: String
        /// It counts in the totals: never when it is cancelled.
        let isValidated: Bool
        /// Its marks are kept, and count nowhere.
        let isCancelled: Bool
        /// Past and not validated.
        let isLate: Bool
        /// After today.
        let isUpcoming: Bool
    }

    /// One student.
    struct Row: Identifiable, Equatable, Sendable {
        let id: UUID
        let name: String
        /// Only in a group, whose students come from several classes.
        let className: String?
        let isArchived: Bool
        /// One per session, in the same order.
        let cells: [Cell]
        /// "2 abs. · 1 oubli"
        let totals: String
        /// "2 A · 1 O"
        let totalsLetters: String
        /// "2 absences, 1 oubli"
        let totalsWords: String
    }

    /// One student in one session.
    struct Cell: Equatable, Sendable {
        /// Nil when the student was not in the session, or left before it.
        let mark: AttendanceMark?
        /// As for the session: never when it is cancelled.
        let isValidated: Bool
        let isCancelled: Bool

        var text: String { cellText(mark, isValidated: isValidated) }
        var words: String { cellWords(mark, isValidated: isValidated, isCancelled: isCancelled) }
        var isAbsent: Bool { mark?.status == .absent }
        var isExempt: Bool { mark?.status == .exempt }
        var forgotKit: Bool { mark?.forgotKit ?? false }
    }

    /// The students of one session. Those who were not in it are not counted.
    struct Counts: Equatable, Sendable {
        /// With those who forgot their kit.
        let present: Int
        /// Among those present.
        let forgottenKits: Int
        let absent: Int
        let exempt: Int
    }

    /// One student in another session than the one shown.
    struct Past: Identifiable, Equatable, Sendable {
        let session: Session
        let cell: Cell

        var id: UUID { session.id }
        var word: String { markWord(cell.mark) }
    }

    /// From the earliest to the latest.
    let sessions: [Session]
    let rows: [Row]
    /// Today's session, else the latest past one, else the first to come.
    let defaultSessionID: UUID?

    @MainActor
    init(sequence: TeachingSequence, store: SenseiStore, today: Date) {
        let calendar = store.calendar
        let ordered = (sequence.sessions ?? []).inOrder()
        let isGroup = sequence.group != nil

        sessions = ordered.enumerated().map { index, session in
            let date = store.date(of: session)
            return Session(
                id: session.id, number: index + 1,
                day: numericDayText(date, calendar: calendar),
                fullDay: shortDayText(date, today: today, calendar: calendar),
                spokenDay: spokenDayText(date, calendar: calendar),
                isValidated: session.isValidated && !session.isCancelled, isCancelled: session.isCancelled,
                isLate: store.needsValidation(session, today: today),
                isUpcoming: session.day > store.day(today))
        }
        defaultSessionID = defaultSessionIndex(
            dates: ordered.map { store.date(of: $0) }, today: today, calendar: calendar
        ).map { ordered[$0].id }

        // The records of each session, by student.
        let records = ordered.map { session in
            Dictionary(
                (session.attendances ?? []).compactMap { record in
                    record.student.map { ($0.id, record) }
                }, uniquingKeysWith: { first, _ in first })
        }
        rows = store.rows(for: sequence).map { student in
            let studentID = student.id
            let exemptions = store.exemptionRanges(of: student)
            let isExpected = store.isExpected(student, in: sequence)
            let cells = ordered.indices.map { index in
                Cell(
                    mark: store.mark(
                        of: records[index][studentID], in: ordered[index], exemptions: exemptions,
                        isExpected: isExpected),
                    isValidated: ordered[index].isValidated && !ordered[index].isCancelled,
                    isCancelled: ordered[index].isCancelled)
            }
            let totals = AttendanceTotals(
                cells.compactMap { cell in
                    cell.mark.map { AttendanceEntry(mark: $0, isValidated: cell.isValidated) }
                })
            return Row(
                id: studentID, name: student.fullName,
                className: isGroup ? student.schoolClass?.name : nil,
                isArchived: student.isArchived, cells: cells,
                totals: totalsText(totals), totalsLetters: SenseiCore.totalsLetters(totals),
                totalsWords: SenseiCore.totalsWords(totals))
        }
    }

    // MARK: One session, one student

    /// Nobody in a cancelled session.
    func counts(at index: Int) -> Counts {
        let marks = sessions[index].isCancelled ? [] : rows.compactMap { $0.cells[index].mark }
        let present = marks.filter { $0.status == .present }
        return Counts(
            present: present.count, forgottenKits: present.count { $0.forgotKit },
            absent: marks.count { $0.status == .absent }, exempt: marks.count { $0.status == .exempt })
    }

    /// The other sessions of a student, from the most recent. An open session is
    /// left out until something is noted in it: nobody is present there yet, and a
    /// student who left is not expected there.
    func history(of row: Row, except index: Int) -> [Past] {
        sessions.indices.reversed().compactMap { other in
            let cell = row.cells[other]
            guard other != index, !cell.text.isEmpty, cell.isValidated || cell.mark != nil
            else { return nil }
            return Past(session: sessions[other], cell: cell)
        }
    }

    // MARK: Late sessions

    var lateCount: Int {
        sessions.count { $0.isLate }
    }

    var oldestLateID: UUID? {
        sessions.first { $0.isLate }?.id
    }

    // MARK: Choosing a session

    /// The place of the session to show: the chosen one while it exists, else
    /// the default one.
    func selectedIndex(chosen: UUID?) -> Int? {
        sessions.firstIndex { $0.id == chosen } ?? sessions.firstIndex { $0.id == defaultSessionID }
    }

    /// The places of the sessions just before this one, four at most.
    func previousIndices(before index: Int) -> Range<Int> {
        max(0, index - 4)..<index
    }
}
