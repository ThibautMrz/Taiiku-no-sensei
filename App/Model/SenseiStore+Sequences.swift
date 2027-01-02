import Foundation
import SenseiCore
import SwiftData

/// Sequences and their sessions. As everywhere in the store, a change is saved
/// before the method returns. Days have no time zone, texts are trimmed,
/// and a sequence starts on the day of its first session.
extension SenseiStore {
    // MARK: Sequences

    /// Creates a sequence with the sessions of `lessons(from:count:following:for:)`.
    func createSequence(
        title: String, activity: String, objective: String, start: Date, sessionCount: Int,
        following schedule: LessonSchedule = .slots, owner: SequenceOwner
    ) throws -> TeachingSequence {
        let lessons = try lessons(from: day(start), count: sessionCount, following: schedule, for: owner)
        guard let firstDay = lessons.first?.day else { throw StoreError.noSessions }
        try refuseOverlap(of: lessons.map(\.day), with: owner.sequences)

        let sequence = TeachingSequence(
            title: title.trimmed, activity: activity.trimmed, objective: objective.trimmed,
            startDay: firstDay)
        context.insert(sequence)
        switch owner {
        case .schoolClass(let schoolClass): sequence.schoolClass = schoolClass
        case .group(let group): sequence.group = group
        }
        for lesson in lessons { insertSession(lesson, in: sequence) }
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
        let (records, plans) = (try records(of: sessions), try plans(of: sessions))
        let assessments = try context.fetch(FetchDescriptor<Assessment>())
            .filter { $0.sequence?.id == sequence.id }
        let results = try context.fetch(FetchDescriptor<CriterionResult>())
            .filter { $0.assessment?.sequence?.id == sequence.id }
        let grades = try context.fetch(FetchDescriptor<Grade>())
            .filter { $0.sequence?.id == sequence.id }
        let uses = try context.fetch(FetchDescriptor<LibraryUse>()).filter { $0.sequence?.id == sequence.id }
        // Detached first, so that the list of its class or group is right at once.
        let (schoolClass, group) = (sequence.schoolClass, sequence.group)
        sequence.schoolClass = nil
        sequence.group = nil
        uses.forEach { context.delete($0) }
        results.forEach { context.delete($0) }
        assessments.forEach { context.delete($0) }
        grades.forEach { context.delete($0) }
        records.forEach { context.delete($0) }
        plans.forEach { context.delete($0) }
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
        let last = ((sequence.sessions ?? []).map(\.day).max() ?? sequence.startDay).start(in: calendar)
        return calendar.date(byAdding: .weekOfYear, value: 1, to: last) ?? last
    }

    @discardableResult
    func addSession(
        on date: Date, time: LessonTime? = nil, place: String = "", to sequence: TeachingSequence
    ) throws -> ClassSession {
        let day = self.day(date)
        let lesson = Lesson(day: day, time: time, place: place.trimmed)
        let allDays = try days(of: sequence, adding: [lesson], replacing: [])
        let oldStart = sequence.startDay
        let session = insertSession(lesson, in: sequence)
        sequence.startDay = allDays.min() ?? day
        try save {
            session.sequence = nil
            sequence.startDay = oldStart
        }
        return session
    }

    /// Keeps the hours and the place.
    func move(_ session: ClassSession, to date: Date) throws {
        try move(session, to: date, time: session.time, place: session.place)
    }

    /// Records set by hand stay. The other marks are computed from the exemptions, and
    /// so follow the new date. `withNext` moves the ones of `next(after:)` by as many
    /// days, to the same hours and place. All are moved, or none.
    func move(
        _ session: ClassSession, to date: Date, time: LessonTime?, place: String, withNext: Bool = false
    ) throws {
        guard let sequence = session.sequence else { return }
        let shift = session.day.days(to: day(date))
        let moved = [session] + (withNext ? next(after: session) : [])
        let old = moved.map { Lesson(day: $0.day, time: $0.time, place: $0.place) }
        let new = old.map { Lesson(day: $0.day.adding(days: shift), time: time, place: place.trimmed) }
        guard new != old else { return }
        let allDays = try days(of: sequence, adding: new, replacing: moved)
        let oldStart = sequence.startDay
        for (session, lesson) in zip(moved, new) { session.write(lesson) }
        sequence.startDay = allDays.min() ?? oldStart
        try save {
            for (session, lesson) in zip(moved, old) { session.write(lesson) }
            sequence.startDay = oldStart
        }
    }

    /// The sessions that repeat this one in the weeks after: the same weekday and
    /// hours. Those validated or cancelled are left as they are.
    func next(after session: ClassSession) -> [ClassSession] {
        (session.sequence?.sessions ?? []).filter {
            $0.day > session.day && $0.day.weekday == session.day.weekday && $0.time == session.time
                && !$0.isValidated && !$0.isCancelled
        }.inOrder()
    }

    /// A session cancelled keeps its records and its preparation, and counts in no
    /// total until it is held again. Its timer stops.
    func setCancelled(_ isCancelled: Bool, for session: ClassSession) throws {
        let old = (isCancelled: session.isCancelled, clock: session.clock)
        session.isCancelled = isCancelled
        if isCancelled { session.clock = nil }
        try save {
            session.isCancelled = old.isCancelled
            session.clock = old.clock
        }
    }

    /// Deletes the session and its records. The last one of a sequence stays.
    func delete(_ session: ClassSession) throws {
        guard let sequence = session.sequence else { return }
        let others = (sequence.sessions ?? []).filter { $0.id != session.id }
        guard let firstDay = others.map(\.day).min() else { throw StoreError.noSessions }
        let (records, plans) = (try records(of: [session]), try plans(of: [session]))
        let oldStart = sequence.startDay
        session.sequence = nil
        records.forEach { context.delete($0) }
        plans.forEach { context.delete($0) }
        context.delete(session)
        sequence.startDay = firstDay
        try save {
            session.sequence = sequence
            sequence.startDay = oldStart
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

    /// The phases, the equipment, the teams and the notebook pages of these sessions, to
    /// delete before them too.
    func plans(of sessions: [ClassSession]) throws -> [any PersistentModel] {
        let ids = Set(sessions.map(\.id))
        func isGoing(_ session: ClassSession?) -> Bool { session.map { ids.contains($0.id) } ?? false }
        let phases = try context.fetch(FetchDescriptor<SessionPhase>()).filter { isGoing($0.session) }
        let bookings = try context.fetch(FetchDescriptor<EquipmentBooking>()).filter { isGoing($0.session) }
        let members = try context.fetch(FetchDescriptor<TeamMember>()).filter { isGoing($0.session) }
        let teams = try context.fetch(FetchDescriptor<SessionTeam>()).filter { isGoing($0.session) }
        let uses = try context.fetch(FetchDescriptor<LibraryUse>()).filter { isGoing($0.session) }
        let pages = try context.fetch(FetchDescriptor<NotebookPage>()).filter { isGoing($0.session) }
        return phases + bookings + members + teams + uses + pages
    }

    /// The caller saves.
    @discardableResult
    func insertSession(_ lesson: Lesson, in sequence: TeachingSequence) -> ClassSession {
        let session = ClassSession(day: lesson.day)
        context.insert(session)
        session.write(lesson)
        session.sequence = sequence
        return session
    }

    // MARK: Rules

    /// The days of the sequence with these lessons, instead of the sessions `replaced`.
    /// Refuses a day in another sequence's range, and two sessions of one day unless
    /// their hours tell them apart.
    private func days(
        of sequence: TeachingSequence, adding lessons: [Lesson], replacing replaced: [ClassSession]
    ) throws -> [SchoolDay] {
        let replacedIDs = Set(replaced.map(\.id))
        let kept = (sequence.sessions ?? []).filter { !replacedIDs.contains($0.id) }
            .map { Lesson(day: $0.day, time: $0.time) }
        for lesson in lessons where kept.contains(where: { $0.isSameMoment(as: lesson) }) {
            throw StoreError.duplicateDay(lesson.day.start(in: calendar))
        }
        let days = (kept + lessons).map(\.day)
        let others = (sequence.owner?.sequences ?? []).filter { $0.id != sequence.id }
        try refuseOverlap(of: days, with: others)
        return days
    }

    /// A class or group follows one sequence at a time.
    func refuseOverlap(of days: [SchoolDay], with others: [TeachingSequence]) throws {
        guard let range = dayRange(covering: days.map { $0.start(in: calendar) }, calendar: calendar)
        else { return }
        let ranges = others.sorted { $0.startDay < $1.startDay }.compactMap { other in
            other.days(calendar: calendar)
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
            ($0.startDay, $0.id.uuidString) < ($1.startDay, $1.id.uuidString)
        }
    }

    /// The sequence of a class or group to show, chosen by `currentSequenceIndex`.
    func current(on today: Date, calendar: Calendar) -> TeachingSequence? {
        let dated = sortedByStart().compactMap { sequence in
            sequence.days(calendar: calendar)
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
