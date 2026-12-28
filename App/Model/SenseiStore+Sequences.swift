import Foundation
import SenseiCore
import SwiftData

/// Sequences and their sessions. As everywhere in the store, a change is saved
/// before the method returns. Days are kept as their start, texts are trimmed,
/// and a sequence starts on the day of its first session.
extension SenseiStore {
    // MARK: Sequences

    /// Creates a sequence of weekly sessions, the first one on the day of `start`.
    func createSequence(
        title: String, activity: String, objective: String, start: Date, sessionCount: Int,
        owner: SequenceOwner
    ) throws -> TeachingSequence {
        let firstDay = calendar.startOfDay(for: start)
        let dates = weeklyDates(from: firstDay, count: sessionCount, calendar: calendar)
            .map { calendar.startOfDay(for: $0) }
        guard !dates.isEmpty else { throw StoreError.noSessions }
        try refuseOverlap(of: dates, with: owner.sequences)

        let sequence = TeachingSequence(
            title: title.trimmed, activity: activity.trimmed, objective: objective.trimmed,
            startDate: firstDay)
        context.insert(sequence)
        switch owner {
        case .schoolClass(let schoolClass): sequence.schoolClass = schoolClass
        case .group(let group): sequence.group = group
        }
        for date in dates {
            let session = ClassSession(date: date)
            context.insert(session)
            session.sequence = sequence
        }
        try save {
            sequence.schoolClass = nil
            sequence.group = nil
        }
        return sequence
    }

    func updateTexts(
        of sequence: TeachingSequence, title: String, activity: String, objective: String
    ) throws {
        let old = (title: sequence.title, activity: sequence.activity, objective: sequence.objective)
        sequence.title = title.trimmed
        sequence.activity = activity.trimmed
        sequence.objective = objective.trimmed
        try save {
            sequence.title = old.title
            sequence.activity = old.activity
            sequence.objective = old.objective
        }
    }

    /// Deletes the sequence with its sessions and their records. Students stay.
    func delete(_ sequence: TeachingSequence) throws {
        let sessions = try context.fetch(FetchDescriptor<ClassSession>())
            .filter { $0.sequence?.id == sequence.id }
        let records = try records(of: sessions)
        // Detached first, so that the list of its class or group is right at once.
        let (schoolClass, group) = (sequence.schoolClass, sequence.group)
        sequence.schoolClass = nil
        sequence.group = nil
        records.forEach { context.delete($0) }
        sessions.forEach { context.delete($0) }
        context.delete(sequence)
        try save {
            sequence.schoolClass = schoolClass
            sequence.group = group
        }
    }

    // MARK: Sessions

    /// The date to propose for one more session: a week after the last one.
    func proposedSessionDate(for sequence: TeachingSequence) -> Date {
        let last = (sequence.sessions ?? []).map(\.date).max() ?? sequence.startDate
        return calendar.date(byAdding: .weekOfYear, value: 1, to: last) ?? last
    }

    @discardableResult
    func addSession(on date: Date, to sequence: TeachingSequence) throws -> ClassSession {
        let day = calendar.startOfDay(for: date)
        let allDays = try days(of: sequence, adding: day, replacing: nil)
        let oldStart = sequence.startDate
        let session = ClassSession(date: day)
        context.insert(session)
        session.sequence = sequence
        sequence.startDate = allDays.min() ?? day
        try save {
            session.sequence = nil
            sequence.startDate = oldStart
        }
        return session
    }

    /// Records set by hand stay. The other marks are computed from the
    /// exemptions, and so follow the new date.
    func move(_ session: ClassSession, to date: Date) throws {
        let day = calendar.startOfDay(for: date)
        guard let sequence = session.sequence, !calendar.isDate(session.date, inSameDayAs: day) else {
            return
        }
        let allDays = try days(of: sequence, adding: day, replacing: session)
        let (oldDate, oldStart) = (session.date, sequence.startDate)
        session.date = day
        sequence.startDate = allDays.min() ?? day
        try save {
            session.date = oldDate
            sequence.startDate = oldStart
        }
    }

    /// Deletes the session and its records. The last one of a sequence stays.
    func delete(_ session: ClassSession) throws {
        guard let sequence = session.sequence else { return }
        let others = (sequence.sessions ?? []).filter { $0.id != session.id }
        guard let firstDay = others.map(\.date).min() else { throw StoreError.noSessions }
        let records = try records(of: [session])
        let oldStart = sequence.startDate
        session.sequence = nil
        records.forEach { context.delete($0) }
        context.delete(session)
        sequence.startDate = firstDay
        try save {
            session.sequence = sequence
            sequence.startDate = oldStart
        }
    }

    /// The attendance records of these sessions, to delete one by one before
    /// them. Left to the cascade rule, a failed save crashes the app: SwiftData
    /// stops on `rollback()` (Apple report FB22325366).
    private func records(of sessions: [ClassSession]) throws -> [Attendance] {
        let ids = Set(sessions.map(\.id))
        return try context.fetch(FetchDescriptor<Attendance>())
            .filter { record in record.session.map { ids.contains($0.id) } ?? false }
    }

    // MARK: Rules

    /// The days of the sequence once `day` is one of them, instead of the day of
    /// `replaced`. Refuses a day taken twice, or in another sequence's range.
    private func days(
        of sequence: TeachingSequence, adding day: Date, replacing replaced: ClassSession?
    ) throws -> [Date] {
        let kept = (sequence.sessions ?? []).filter { $0.id != replaced?.id }.map(\.date)
        guard !kept.contains(where: { calendar.isDate($0, inSameDayAs: day) }) else {
            throw StoreError.duplicateDay(day)
        }
        let days = kept + [day]
        let others = (sequence.owner?.sequences ?? []).filter { $0.id != sequence.id }
        try refuseOverlap(of: days, with: others)
        return days
    }

    /// A class or group follows one sequence at a time.
    private func refuseOverlap(of days: [Date], with others: [TeachingSequence]) throws {
        guard let range = dayRange(covering: days, calendar: calendar) else { return }
        let ranges = others.sorted { $0.startDate < $1.startDate }.compactMap { other in
            dayRange(covering: (other.sessions ?? []).map(\.date), calendar: calendar)
                .map { (activity: other.activity, range: $0) }
        }
        if let index = firstOverlap(of: range, in: ranges.map(\.range), calendar: calendar) {
            throw StoreError.overlap(activity: ranges[index].activity, end: ranges[index].range.end)
        }
    }
}

extension Sequence<TeachingSequence> {
    /// From the earliest to the latest.
    func sortedByStart() -> [TeachingSequence] {
        sorted {
            ($0.startDate, $0.id.uuidString) < ($1.startDate, $1.id.uuidString)
        }
    }

    /// The sequence of a class or group to show, chosen by `currentSequenceIndex`.
    func current(on today: Date, calendar: Calendar) -> TeachingSequence? {
        let dated = sortedByStart().compactMap { sequence in
            dayRange(covering: (sequence.sessions ?? []).map(\.date), calendar: calendar)
                .map { (sequence: sequence, range: $0) }
        }
        let index = currentSequenceIndex(dated.map(\.range), today: today, calendar: calendar)
        return index.map { dated[$0].sequence }
    }
}

extension SequenceOwner {
    /// Of the sequence that the board shows first. Nil without one.
    func currentActivity(on today: Date, calendar: Calendar) -> String? {
        sequences.current(on: today, calendar: calendar)?.activity
    }
}
