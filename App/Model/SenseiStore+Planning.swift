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
    /// They follow its slots, and are refused when two of these meet. Without any slot that comes, there is one each week on
    /// the weekday of `start`, its hours still to be given.
    func lessons(from start: SchoolDay, count: Int, for owner: SequenceOwner) throws -> [Lesson] {
        let breaks = try context.fetch(FetchDescriptor<SchoolBreak>()).compactMap(\.days)
        let slots = owner.timeSlots.compactMap(\.slot)
        for (index, slot) in slots.enumerated() { try refuseConflict(of: slot, with: slots.dropFirst(index + 1)) }
        let planned = plannedLessons(
            from: start, count: count, slots: slots, letters: try weekLetters(),
            breaks: breaks)
        if count > 0, planned.count == count {
            return planned.map { Lesson(day: $0.day, time: $0.time, place: $0.place) }
        }
        // Two years at most, as for the slots.
        return (0..<104).map { start.adding(days: 7 * $0) }
            .filter { day in !breaks.contains { $0.contains(day) } }
            .prefix(max(count, 0)).map { Lesson(day: $0) }
    }

    /// A class or a group has one lesson at a time.
    private func refuseConflict(of slot: WeeklySlot, with others: some Sequence<WeeklySlot>) throws {
        if others.contains(where: slot.overlaps) { throw StoreError.slotConflict(weekday: slot.weekday) }
    }

    /// Refuses one that can come at the same moment as another one of `owner`.
    @discardableResult
    func addSlot(_ values: WeeklySlot, to owner: SequenceOwner) throws -> TimeSlot {
        try refuseConflict(of: values, with: owner.timeSlots.compactMap(\.slot))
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
        let all = slot.schoolClass?.timeSlots ?? slot.group?.timeSlots ?? []
        try refuseConflict(of: values, with: all.filter { $0.id != slot.id }.compactMap(\.slot))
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
    func copy(_ source: TeachingSequence, to owner: SequenceOwner, from start: SchoolDay) throws -> TeachingSequence {
        let models = (source.sessions ?? []).filter { !$0.isCancelled }.inOrder()
        let lessons = try lessons(from: start, count: models.count, for: owner)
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
