import Foundation
import SenseiCore
import SwiftData

// The timetable, the preparation of the sessions and their equipment. The rules of
// Models.swift apply here too.

/// A lesson that comes back each week, or one week out of two. The sessions are made
/// from it once: changing it leaves those that exist as they are.
@Model final class TimeSlot {
    var id: UUID = UUID()
    /// From 1 on Monday to 7 on Sunday.
    var weekday: Int = 1
    var cycleRaw: String = "every"
    /// Since midnight.
    var startMinute: Int = 480
    var durationMinutes: Int = 55
    var place: String = ""
    /// Belongs to a class or to a group, never both.
    var schoolClass: SchoolClass?
    var group: StudentGroup?

    /// Nil when the hours stored are not possible.
    var slot: WeeklySlot? {
        LessonTime(start: startMinute, duration: durationMinutes).map {
            WeeklySlot(weekday: weekday, cycle: WeekCycle(rawValue: cycleRaw) ?? .every, time: $0, place: place)
        }
    }

    init(_ slot: WeeklySlot, id: UUID = UUID()) {
        self.id = id
        write(slot)
    }

    func write(_ slot: WeeklySlot) {
        weekday = slot.weekday
        cycleRaw = slot.cycle.rawValue
        startMinute = slot.time.start
        durationMinutes = slot.time.duration
        place = slot.place
    }
}

/// Holidays, or a day without lessons. Both days are included.
@Model final class SchoolBreak {
    var id: UUID = UUID()
    var name: String = ""
    var startDayNumber: Int = 0
    var endDayNumber: Int = 0

    var startDay: SchoolDay { SchoolDay(number: startDayNumber) ?? .unknown }
    var endDay: SchoolDay { SchoolDay(number: endDayNumber) ?? .unknown }
    /// Nil when it ends before it starts.
    var days: ClosedRange<SchoolDay>? { startDay <= endDay ? startDay...endDay : nil }

    init(name: String, days: ClosedRange<SchoolDay>, id: UUID = UUID()) {
        self.id = id
        self.name = name
        startDayNumber = days.lowerBound.number
        endDayNumber = days.upperBound.number
    }
}

/// A week A, from which the weeks A and B alternate until the next one of these.
@Model final class WeekLetterStart {
    var id: UUID = UUID()
    var dayNumber: Int = 0

    var day: SchoolDay { SchoolDay(number: dayNumber) ?? .unknown }

    init(day: SchoolDay, id: UUID = UUID()) {
        self.id = id
        dayNumber = day.number
    }
}

/// A part of a session, in the order of `position`.
@Model final class SessionPhase {
    var id: UUID = UUID()
    var title: String = ""
    /// The exercise and how the students are organised.
    var details: String = ""
    var durationMinutes: Int = 0
    /// Place in the session, from 0.
    var position: Int = 0
    var session: ClassSession?

    init(title: String, details: String = "", durationMinutes: Int, position: Int, id: UUID = UUID()) {
        self.id = id
        self.title = title
        self.details = details
        self.durationMinutes = durationMinutes
        self.position = position
    }
}

@Model final class EquipmentItem {
    var id: UUID = UUID()
    var name: String = ""
    /// How many the school has.
    var quantity: Int = 1
    var isArchived: Bool = false
    @Relationship(deleteRule: .cascade, inverse: \EquipmentBooking.item)
    var bookings: [EquipmentBooking]?

    init(name: String, quantity: Int, isArchived: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.isArchived = isArchived
    }
}

/// What a session needs of an item, once at most, with its line of the checklist.
@Model final class EquipmentBooking {
    var id: UUID = UUID()
    var quantity: Int = 1
    var isReady: Bool = false
    var session: ClassSession?
    var item: EquipmentItem?

    init(quantity: Int, isReady: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.quantity = quantity
        self.isReady = isReady
    }
}
