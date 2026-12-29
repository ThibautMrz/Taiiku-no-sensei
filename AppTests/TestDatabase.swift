import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A database in memory, and models inserted by hand so that each test depends
/// only on the rule it checks. Dates are in Paris time.
@MainActor
struct TestDatabase {
    let container: ModelContainer
    let context: ModelContext
    let calendar: Calendar
    let store: SenseiStore

    init() throws {
        container = try SenseiDatabase.inMemory()
        context = container.mainContext
        var paris = Calendar(identifier: .gregorian)
        paris.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        calendar = paris
        store = SenseiStore(context: context, calendar: paris)
    }

    func day(_ month: Int, _ day: Int, hour: Int = 0, year: Int = 2026) throws -> Date {
        try #require(
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    func schoolClass(_ name: String) -> SchoolClass {
        let schoolClass = SchoolClass(name: name, level: .seconde, track: .gt, schoolYear: "2026-2027")
        context.insert(schoolClass)
        return schoolClass
    }

    func group(_ name: String, students: [Student]) -> StudentGroup {
        let group = StudentGroup(name: name, schoolYear: "2026-2027")
        context.insert(group)
        group.students = students
        return group
    }

    func student(_ name: String, in schoolClass: SchoolClass) -> Student {
        let student = Student(fullName: name)
        context.insert(student)
        student.schoolClass = schoolClass
        return student
    }

    func sequence(
        _ title: String, activity: String = "Badminton", owner: SequenceOwner, dates: [Date]
    ) throws -> TeachingSequence {
        let sequence = TeachingSequence(
            title: title, activity: activity, objective: "", startDate: try #require(dates.first))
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
        try context.save()
        return sequence
    }
}

extension TeachingSequence {
    var sessionsByDate: [ClassSession] {
        (sessions ?? []).sorted { $0.date < $1.date }
    }
}
