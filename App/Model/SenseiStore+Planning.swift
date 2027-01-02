import Foundation
import SenseiCore
import SwiftData

/// When and where a session is held.
struct Lesson: Equatable {
    var day: SchoolDay
    /// Nil until the hours are known.
    var time: LessonTime?
    var place = ""

    /// On the same day, unless their hours tell them apart.
    func isSameMoment(as other: Lesson) -> Bool {
        guard day == other.day else { return false }
        guard let time, let otherTime = other.time else { return true }
        return time.overlaps(otherTime)
    }
}

/// Where the sessions of a new sequence come from.
enum LessonSchedule: Equatable {
    /// The slots of the class or the group.
    case slots
    /// The same hours and place for all.
    case weekly(WeeklySlot)
}

/// The sessions that a new sequence would have.
struct SequencePlan: Equatable {
    /// A lesson that the holidays take.
    struct Skipped: Equatable {
        let day: SchoolDay
        /// Of the break. It can be empty.
        let name: String
    }

    var lessons: [Lesson] = []
    var skipped: [Skipped] = []
}

extension ClassSession {
    func write(_ lesson: Lesson) {
        day = lesson.day
        time = lesson.time
        place = lesson.place
    }
}

/// A phase as the teacher writes it.
struct PhaseDraft: Equatable, Identifiable {
    /// That of the phase it changes, or a new one.
    var id = UUID()
    var title = ""
    var details = ""
    var durationMinutes = 0
}

extension SequenceOwner {
    var isArchived: Bool {
        switch self {
        case .schoolClass(let schoolClass): schoolClass.isArchived
        case .group(let group): group.isArchived
        }
    }

    var timeSlots: [TimeSlot] {
        switch self {
        case .schoolClass(let schoolClass): schoolClass.timeSlots ?? []
        case .group(let group): group.timeSlots ?? []
        }
    }
}

/// The timetable, the preparation of the sessions and their equipment. As everywhere
/// in the store, a change is saved before the method returns.
extension SenseiStore {
    // MARK: Timetable

    func weekLetters() throws -> WeekLetters {
        WeekLetters(firstWeeks: try context.fetch(FetchDescriptor<WeekLetterStart>()).map(\.day))
    }

    /// The next lessons of a class or a group from `start`, outside of the holidays.
    /// Those of its slots are refused when two of these meet, or when one is too late for
    /// a new lesson. Only without any slot, there is one each week on the weekday of
    /// `start`, its hours still to be given. There can be fewer lessons than asked: see
    /// `lessons(from:count:following:for:)`.
    func plan(
        from start: SchoolDay, count: Int, following schedule: LessonSchedule = .slots, for owner: SequenceOwner
    ) throws -> SequencePlan {
        let breaks = try context.fetch(FetchDescriptor<SchoolBreak>())
        let slots: [WeeklySlot] =
            switch schedule {
            case .slots: try owner.timeSlots.compactMap(\.slot).map { try newLessons(of: $0) }
            case .weekly(let slot): [slot]
            }
        for (index, slot) in slots.enumerated() { try refuseConflict(of: slot, with: slots.dropFirst(index + 1)) }
        func named(_ days: [SchoolDay]) -> [SequencePlan.Skipped] {
            days.map { day in
                SequencePlan.Skipped(day: day, name: breaks.first { $0.days?.contains(day) == true }?.name ?? "")
            }
        }
        if !slots.isEmpty {
            let planned = lessonPlan(
                from: start, count: count, slots: slots, letters: try weekLetters(), breaks: breaks.compactMap(\.days))
            return SequencePlan(
                lessons: planned.lessons.map { Lesson(day: $0.day, time: $0.time, place: $0.place.trimmed) },
                skipped: named(planned.skipped))
        }
        var (days, skipped): ([SchoolDay], [SchoolDay]) = ([], [])
        // Two years at most, as for the slots.
        for week in 0..<104 where days.count < count {
            let day = start.adding(days: 7 * week)
            if breaks.contains(where: { $0.days?.contains(day) == true }) { skipped.append(day) } else { days.append(day) }
        }
        return SequencePlan(lessons: days.map { Lesson(day: $0) }, skipped: named(skipped))
    }

    /// Those of the plan, to create them: all of them, or none.
    func lessons(
        from start: SchoolDay, count: Int, following schedule: LessonSchedule, for owner: SequenceOwner
    ) throws -> [Lesson] {
        guard count > 0 else { throw StoreError.noSessions }
        let lessons = try plan(from: start, count: count, following: schedule, for: owner).lessons
        guard lessons.count == count else { throw StoreError.tooFewLessons(found: lessons.count, asked: count) }
        return lessons
    }

    private func newLessons(of slot: WeeklySlot) throws -> WeeklySlot {
        guard let new = slot.forNewLessons else {
            throw StoreError.lateSlot(weekday: slot.weekday, start: slot.time.start)
        }
        return new
    }

    /// As long as the next lessons. One that is too late for them keeps its own hours.
    private func hours(of slots: [TimeSlot]) -> [WeeklySlot] {
        slots.compactMap(\.slot).map { $0.forNewLessons ?? $0 }
    }

    /// The hours and the place that most sessions of the sequence have, those of the
    /// latest ones if several are as frequent. They are proposed for one more session.
    func usualLesson(of sequence: TeachingSequence) -> (start: Int, place: String)? {
        var counts: [String: Int] = [:]
        var best: (count: Int, start: Int, place: String)?
        for session in (sequence.sessions ?? []).inOrder() {
            guard let start = session.time?.start else { continue }
            let count = counts["\(start) \(session.place)", default: 0] + 1
            counts["\(start) \(session.place)"] = count
            if count >= best?.count ?? 0 { best = (count, start, session.place) }
        }
        return best.map { ($0.start, $0.place) }
    }

    // MARK: What to check

    /// What the teacher should know of each of these lessons: a break, a class or a
    /// place already taken. Nothing prevents them. `replaced` are the sessions that move.
    func warnings(
        for lessons: [Lesson], of owner: SequenceOwner, replacing replaced: [ClassSession] = []
    ) throws -> [[String]] {
        guard let first = lessons.map(\.day.number).min(), let last = lessons.map(\.day.number).max() else { return [] }
        let breaks = try context.fetch(FetchDescriptor<SchoolBreak>())
        let replacedIDs = Set(replaced.map(\.id))
        var names: [UUID: String] = [:]
        var others: [SchoolDay: [TimetableEntry]] = [:]
        // The same class comes back each week: its students are read once.
        var students: [UUID: Set<UUID>] = [:]
        func entry(_ lesson: Lesson, id: UUID, of owner: SequenceOwner, isCancelled: Bool) -> TimetableEntry {
            let expected = students[owner.id] ?? Set(owner.students.filter { !$0.isArchived }.map(\.id))
            students[owner.id] = expected
            return TimetableEntry(
                id: id, day: lesson.day, time: lesson.time, place: lesson.place.trimmed, ownerID: owner.id,
                studentIDs: expected, isCancelled: isCancelled)
        }
        let sessions = try context.fetch(
            FetchDescriptor(predicate: #Predicate<ClassSession> { $0.dayNumber >= first && $0.dayNumber <= last }))
        for session in sessions where !replacedIDs.contains(session.id) {
            guard let other = session.sequence?.owner, !other.isArchived else { continue }
            names[session.id] = other.name
            others[session.day, default: []].append(
                entry(
                    Lesson(day: session.day, time: session.time, place: session.place), id: session.id, of: other,
                    isCancelled: session.isCancelled))
        }
        return lessons.map { lesson in
            let pause = breaks.first { $0.days?.contains(lesson.day) == true }
            let found = conflicts(
                of: entry(lesson, id: UUID(), of: owner, isCancelled: false), with: others[lesson.day] ?? [])
            return (pause.map { ["Ce jour est sans cours : \($0.name.isEmpty ? "vacances" : $0.name)."] } ?? [])
                + found.map { conflictText($0, names: names) }
        }
    }

    /// The sessions that a break covers, in order. They stay as they are, with their marks
    /// and their preparation: the teacher moves or cancels each one.
    func sessions(during days: ClosedRange<SchoolDay>) throws -> [ClassSession] {
        let (first, last) = (days.lowerBound.number, days.upperBound.number)
        return try context.fetch(
            FetchDescriptor(
                predicate: #Predicate<ClassSession> { $0.dayNumber >= first && $0.dayNumber <= last && !$0.isCancelled })
        )
        .filter { $0.sequence?.owner.map { !$0.isArchived } ?? false }
        .inOrder()
    }

    /// A class or a group has one lesson at a time.
    private func refuseConflict(of slot: WeeklySlot, with others: some Sequence<WeeklySlot>) throws {
        if others.contains(where: slot.overlaps) { throw StoreError.slotConflict(weekday: slot.weekday) }
    }

    /// Refuses one that can come at the same moment as another one of `owner`.
    @discardableResult
    func addSlot(_ values: WeeklySlot, to owner: SequenceOwner) throws -> TimeSlot {
        let values = try newLessons(of: values)
        try refuseConflict(of: values, with: hours(of: owner.timeSlots))
        let slot = TimeSlot(values)
        slot.place = values.place.trimmed
        context.insert(slot)
        switch owner {
        case .schoolClass(let schoolClass): slot.schoolClass = schoolClass
        case .group(let group): slot.group = group
        }
        try save {
            slot.schoolClass = nil
            slot.group = nil
        }
        return slot
    }

    /// The sessions that exist stay as they are. Refuses the same as `addSlot`.
    func update(_ slot: TimeSlot, to values: WeeklySlot) throws {
        let values = try newLessons(of: values)
        let all = slot.schoolClass?.timeSlots ?? slot.group?.timeSlots ?? []
        try refuseConflict(of: values, with: hours(of: all.filter { $0.id != slot.id }))
        let old = slot.slot
        slot.write(values)
        slot.place = values.place.trimmed
        try save { if let old { slot.write(old) } }
    }

    /// The sessions made from it stay.
    func delete(_ slot: TimeSlot) throws {
        let (schoolClass, group) = (slot.schoolClass, slot.group)
        slot.schoolClass = nil
        slot.group = nil
        context.delete(slot)
        try save {
            slot.schoolClass = schoolClass
            slot.group = group
        }
    }

    @discardableResult
    func addBreak(named name: String, days: ClosedRange<SchoolDay>) throws -> SchoolBreak {
        let item = SchoolBreak(name: name.trimmed, days: days)
        context.insert(item)
        try save()
        return item
    }

    func update(_ item: SchoolBreak, name: String, days: ClosedRange<SchoolDay>) throws {
        let old = (name: item.name, start: item.startDayNumber, end: item.endDayNumber)
        item.name = name.trimmed
        item.startDayNumber = days.lowerBound.number
        item.endDayNumber = days.upperBound.number
        try save {
            item.name = old.name
            item.startDayNumber = old.start
            item.endDayNumber = old.end
        }
    }

    func delete(_ item: SchoolBreak) throws {
        context.delete(item)
        try save()
    }

    /// The week of `day` is a week A, and the letters alternate from there.
    func startWeeksA(on day: SchoolDay) throws {
        let monday = day.monday
        guard try !context.fetch(FetchDescriptor<WeekLetterStart>()).contains(where: { $0.day.monday == monday })
        else { return }
        context.insert(WeekLetterStart(day: monday))
        try save()
    }

    func delete(_ start: WeekLetterStart) throws {
        context.delete(start)
        try save()
    }

    // MARK: Preparation

    /// The phases of the session become these, in this order. The timer stays on its
    /// phase, which cannot be deleted while it is under way.
    func prepare(_ session: ClassSession, objective: String, notes: String, phases drafts: [PhaseDraft]) throws {
        let oldClock = session.clock
        let newClock = try clock(of: session, after: drafts)
        let oldTexts = (objective: session.objective, notes: session.notes)
        session.clock = newClock
        session.objective = objective.trimmed
        session.notes = notes.trimmed
        let old = session.phases ?? []
        let oldDrafts = session.phaseDrafts
        let byID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let keptIDs = Set(drafts.map(\.id))
        let removed = old.filter { !keptIDs.contains($0.id) }
        var added: [SessionPhase] = []
        for (position, draft) in drafts.enumerated() {
            if let phase = byID[draft.id] {
                phase.write(draft, position: position)
            } else {
                added.append(insertPhase(draft, position: position, in: session))
            }
        }
        for phase in removed {
            phase.session = nil
            context.delete(phase)
        }
        try save {
            session.clock = oldClock
            session.objective = oldTexts.objective
            session.notes = oldTexts.notes
            added.forEach { $0.session = nil }
            removed.forEach { $0.session = session }
            for (position, draft) in oldDrafts.enumerated() { byID[draft.id]?.write(draft, position: position) }
        }
    }

    /// The clock counts the phases by their place, which the drafts can change.
    private func clock(of session: ClassSession, after drafts: [PhaseDraft]) throws -> FieldClock? {
        let phases = session.phaseDrafts
        guard let clock = session.clock, phases.indices.contains(clock.phase) else { return session.clock }
        guard let place = drafts.firstIndex(where: { $0.id == phases[clock.phase].id }) else {
            throw StoreError.phaseUnderWay
        }
        return clock.moved(to: place)
    }

    private func insertPhase(_ draft: PhaseDraft, position: Int, in session: ClassSession) -> SessionPhase {
        let phase = SessionPhase(title: "", durationMinutes: 0, position: position, id: draft.id)
        context.insert(phase)
        phase.write(draft, position: position)
        phase.session = session
        return phase
    }

    /// A new sequence for `owner` from `start`, with the texts, the phases and the
    /// equipment of `source`, session by session. No mark is copied, and nothing is
    /// ready yet.
    @discardableResult
    func copy(
        _ source: TeachingSequence, to owner: SequenceOwner, from start: SchoolDay,
        following schedule: LessonSchedule = .slots
    ) throws -> TeachingSequence {
        let models = (source.sessions ?? []).filter { !$0.isCancelled }.inOrder()
        let lessons = try lessons(from: start, count: models.count, following: schedule, for: owner)
        guard let firstDay = lessons.first?.day else { throw StoreError.noSessions }
        try refuseOverlap(of: lessons.map(\.day), with: owner.sequences)
        let sequence = TeachingSequence(
            title: source.title, activity: source.activity, objective: source.objective, startDay: firstDay)
        context.insert(sequence)
        sequence.framework = source.framework
        switch owner {
        case .schoolClass(let schoolClass): sequence.schoolClass = schoolClass
        case .group(let group): sequence.group = group
        }
        var bookings: [EquipmentBooking] = []
        var uses = insertUses(copying: source.libraryUses) { $0.sequence = sequence }
        for (model, lesson) in zip(models, lessons) {
            let session = insertSession(lesson, in: sequence)
            session.objective = model.objective
            session.notes = model.notes
            for (position, draft) in model.phaseDrafts.enumerated() {
                var draft = draft
                draft.id = UUID()
                _ = insertPhase(draft, position: position, in: session)
            }
            uses += insertUses(copying: model.libraryUses) { $0.session = session }
            for booking in model.bookings ?? [] {
                guard let item = booking.item, !item.isArchived else { continue }
                bookings.append(insertBooking(of: item, quantity: booking.quantity, in: session))
            }
        }
        try save {
            sequence.schoolClass = nil
            sequence.group = nil
            sequence.framework = nil
            bookings.forEach { $0.item = nil }
            uses.forEach { $0.item = nil }
        }
        return sequence
    }

    /// The same items for another sequence or session. The files are not copied.
    private func insertUses(copying old: [LibraryUse]?, _ link: (LibraryUse) -> Void) -> [LibraryUse] {
        (old ?? []).compactMap { model in
            guard let item = model.item else { return nil }
            let use = LibraryUse()
            context.insert(use)
            use.item = item
            link(use)
            return use
        }
    }

    // MARK: Equipment

    @discardableResult
    func createItem(named name: String, quantity: Int) throws -> EquipmentItem {
        let item = EquipmentItem(name: name.trimmed, quantity: equipmentQuantity(quantity))
        context.insert(item)
        try save()
        return item
    }

    func update(_ item: EquipmentItem, name: String, quantity: Int, isArchived: Bool) throws {
        let old = (name: item.name, quantity: item.quantity, isArchived: item.isArchived)
        item.name = name.trimmed
        item.quantity = equipmentQuantity(quantity)
        item.isArchived = isArchived
        try save {
            item.name = old.name
            item.quantity = old.quantity
            item.isArchived = old.isArchived
        }
    }

    /// Deletes the item and what the sessions needed of it. Archiving keeps both.
    func delete(_ item: EquipmentItem) throws {
        try context.fetch(FetchDescriptor<EquipmentBooking>())
            .filter { $0.item?.id == item.id }
            .forEach { context.delete($0) }
        context.delete(item)
        try save()
    }

    /// What the session needs of the item. Zero takes it off the list.
    func book(_ quantity: Int, of item: EquipmentItem, for session: ClassSession) throws {
        let quantity = equipmentQuantity(quantity)
        let current = (session.bookings ?? []).first { $0.item?.id == item.id }
        switch (current, quantity) {
        case (let booking?, 1...):
            let old = booking.quantity
            booking.quantity = quantity
            try save { booking.quantity = old }
        case (let booking?, _):
            booking.session = nil
            booking.item = nil
            context.delete(booking)
            try save {
                booking.session = session
                booking.item = item
            }
        case (nil, 1...):
            let booking = insertBooking(of: item, quantity: quantity, in: session)
            try save {
                booking.session = nil
                booking.item = nil
            }
        default: break
        }
    }

    func setReady(_ isReady: Bool, for booking: EquipmentBooking) throws {
        let old = booking.isReady
        booking.isReady = isReady
        try save { booking.isReady = old }
    }

    /// How many of the item the other sessions leave at the hours of this one.
    func available(_ item: EquipmentItem, for session: ClassSession) -> Int {
        let others = (item.bookings ?? []).compactMap { booking -> EquipmentNeed? in
            guard let other = booking.session, !other.isCancelled else { return nil }
            return EquipmentNeed(sessionID: other.id, day: other.day, time: other.time, quantity: booking.quantity)
        }
        return availableQuantity(
            for: EquipmentNeed(sessionID: session.id, day: session.day, time: session.time, quantity: 0),
            owned: item.quantity, others: others)
    }

    private func insertBooking(
        of item: EquipmentItem, quantity: Int, in session: ClassSession
    ) -> EquipmentBooking {
        let booking = EquipmentBooking(quantity: quantity)
        context.insert(booking)
        booking.session = session
        booking.item = item
        return booking
    }
}

extension ClassSession {
    /// In order.
    var phaseDrafts: [PhaseDraft] {
        (phases ?? []).sorted { ($0.position, $0.id.uuidString) < ($1.position, $1.id.uuidString) }
            .map {
                PhaseDraft(id: $0.id, title: $0.title, details: $0.details, durationMinutes: $0.durationMinutes)
            }
    }
}

extension SessionPhase {
    fileprivate func write(_ draft: PhaseDraft, position: Int) {
        title = draft.title.trimmed
        details = draft.details.trimmed
        durationMinutes = phaseMinutes(draft.durationMinutes)
        self.position = position
    }
}

extension Sequence<ClassSession> {
    /// By day, then by hour. A session without hours comes last in its day.
    func inOrder() -> [ClassSession] {
        sorted {
            ($0.dayNumber, $0.startMinute ?? .max, $0.id.uuidString)
                < ($1.dayNumber, $1.startMinute ?? .max, $1.id.uuidString)
        }
    }
}
