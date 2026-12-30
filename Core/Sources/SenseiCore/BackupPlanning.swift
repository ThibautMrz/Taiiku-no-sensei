import Foundation

/// The timetable, the preparation and the equipment in a backup. Missing before
/// version 3.
extension BackupContent {
    public struct TimeSlot: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var weekday: Int
        public var cycle: WeekCycle
        public var startMinute: Int
        public var durationMinutes: Int
        public var place: String
        public var schoolClassID: UUID?
        public var groupID: UUID?

        public init(
            id: UUID, weekday: Int, cycle: WeekCycle, startMinute: Int, durationMinutes: Int, place: String,
            schoolClassID: UUID?, groupID: UUID?
        ) {
            self.id = id
            self.weekday = weekday
            self.cycle = cycle
            self.startMinute = startMinute
            self.durationMinutes = durationMinutes
            self.place = place
            self.schoolClassID = schoolClassID
            self.groupID = groupID
        }

        public var slot: WeeklySlot? {
            guard (1...7).contains(weekday) else { return nil }
            return LessonTime(start: startMinute, duration: durationMinutes).map {
                WeeklySlot(weekday: weekday, cycle: cycle, time: $0, place: place)
            }
        }
    }

    public struct SchoolBreak: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var startDay: SchoolDay
        public var endDay: SchoolDay

        public init(id: UUID, name: String, startDay: SchoolDay, endDay: SchoolDay) {
            self.id = id
            self.name = name
            self.startDay = startDay
            self.endDay = endDay
        }
    }

    /// A week A from which the letters alternate.
    public struct WeekLetterStart: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var day: SchoolDay

        public init(id: UUID, day: SchoolDay) {
            self.id = id
            self.day = day
        }
    }

    public struct SessionPhase: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var title: String
        public var details: String
        public var durationMinutes: Int
        public var position: Int
        public var sessionID: UUID

        public init(id: UUID, title: String, details: String, durationMinutes: Int, position: Int, sessionID: UUID) {
            self.id = id
            self.title = title
            self.details = details
            self.durationMinutes = durationMinutes
            self.position = position
            self.sessionID = sessionID
        }
    }

    public struct EquipmentItem: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var quantity: Int
        public var isArchived: Bool

        public init(id: UUID, name: String, quantity: Int, isArchived: Bool) {
            self.id = id
            self.name = name
            self.quantity = quantity
            self.isArchived = isArchived
        }
    }

    public struct EquipmentBooking: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var quantity: Int
        public var isReady: Bool
        public var sessionID: UUID
        public var itemID: UUID

        public init(id: UUID, quantity: Int, isReady: Bool, sessionID: UUID, itemID: UUID) {
            self.id = id
            self.quantity = quantity
            self.isReady = isReady
            self.sessionID = sessionID
            self.itemID = itemID
        }
    }

    /// The links and the values of what is above, and the hours of the sessions.
    var hasValidPlanning: Bool {
        func areUnique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
        guard areUnique(timeSlots.map(\.id)), areUnique(breaks.map(\.id)), areUnique(weekStarts.map(\.id)),
            areUnique(phases.map(\.id)), areUnique(equipment.map(\.id)), areUnique(bookings.map(\.id))
        else { return false }
        let classIDs = Set(schoolClasses.map(\.id))
        let groupIDs = Set(groups.map(\.id))
        let sessionIDs = Set(sessions.map(\.id))
        let itemIDs = Set(equipment.map(\.id))
        let slotsAreValid = timeSlots.allSatisfy { slot in
            let hasOwner =
                switch (slot.schoolClassID, slot.groupID) {
                case (let classID?, nil): classIDs.contains(classID)
                case (nil, let groupID?): groupIDs.contains(groupID)
                default: false
                }
            return hasOwner && slot.slot != nil
        }
        return slotsAreValid && sessions.allSatisfy(\.hasValidHours)
            && breaks.allSatisfy { $0.startDay <= $0.endDay }
            && phases.allSatisfy { phaseMinutes($0.durationMinutes) == $0.durationMinutes && sessionIDs.contains($0.sessionID) }
            && equipment.allSatisfy { equipmentQuantity($0.quantity) == $0.quantity }
            && bookings.allSatisfy {
                $0.quantity >= 1 && equipmentQuantity($0.quantity) == $0.quantity && sessionIDs.contains($0.sessionID) && itemIDs.contains($0.itemID)
            }
    }
}

extension BackupContent.ClassSession {
    /// Both or neither.
    fileprivate var hasValidHours: Bool {
        switch (startMinute, durationMinutes) {
        case (let start?, let duration?): LessonTime(start: start, duration: duration) != nil
        case (nil, nil): true
        default: false
        }
    }
}
