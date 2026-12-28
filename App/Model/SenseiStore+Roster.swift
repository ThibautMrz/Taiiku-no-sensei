import Foundation
import SenseiCore
import SwiftData

/// Classes, groups and students. As everywhere in the store, a change is saved
/// before the method returns. Names are trimmed.
extension SenseiStore {
    // MARK: Classes

    func createClass(
        name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String
    ) throws -> SchoolClass {
        let schoolClass = SchoolClass(
            name: name.trimmed, level: level, track: track, schoolYear: schoolYear)
        context.insert(schoolClass)
        try save()
        return schoolClass
    }

    func update(
        _ schoolClass: SchoolClass, name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String
    ) throws {
        let old = (
            name: schoolClass.name, level: schoolClass.levelRaw, track: schoolClass.trackRaw,
            schoolYear: schoolClass.schoolYear)
        schoolClass.name = name.trimmed
        schoolClass.level = level
        schoolClass.track = track
        schoolClass.schoolYear = schoolYear
        try save {
            schoolClass.name = old.name
            schoolClass.levelRaw = old.level
            schoolClass.trackRaw = old.track
            schoolClass.schoolYear = old.schoolYear
        }
    }

    /// Its students are not archived themselves, so that a restored class is as it was.
    func setArchived(_ isArchived: Bool, for schoolClass: SchoolClass) throws {
        let wasArchived = schoolClass.isArchived
        schoolClass.isArchived = isArchived
        try save { schoolClass.isArchived = wasArchived }
    }

    // MARK: Groups

    func createGroup(name: String, schoolYear: String, members: [Student]) throws -> StudentGroup {
        let group = StudentGroup(name: name.trimmed, schoolYear: schoolYear)
        context.insert(group)
        group.students = members.filter { !$0.isArchived }
        try save { group.students = [] }
        return group
    }

    /// `members` are the students chosen among those not archived. Archived
    /// members cannot be chosen, so they stay in the group.
    func update(_ group: StudentGroup, name: String, schoolYear: String, members: [Student]) throws {
        let old = (name: group.name, schoolYear: group.schoolYear, students: group.students ?? [])
        group.name = name.trimmed
        group.schoolYear = schoolYear
        group.students = members.filter { !$0.isArchived } + old.students.filter(\.isArchived)
        try save {
            group.name = old.name
            group.schoolYear = old.schoolYear
            group.students = old.students
        }
    }

    func setArchived(_ isArchived: Bool, for group: StudentGroup) throws {
        let wasArchived = group.isArchived
        group.isArchived = isArchived
        try save { group.isArchived = wasArchived }
    }

    // MARK: One student

    func addStudent(named name: String, to schoolClass: SchoolClass) throws -> Student {
        let student = Student(fullName: name.trimmed)
        context.insert(student)
        student.schoolClass = schoolClass
        try save { student.schoolClass = nil }
        return student
    }

    func rename(_ student: Student, to name: String) throws {
        let oldName = student.fullName
        student.fullName = name.trimmed
        try save { student.fullName = oldName }
    }

    /// An archived student leaves the lists and keeps their history.
    func setArchived(_ isArchived: Bool, for student: Student) throws {
        let wasArchived = student.isArchived
        student.isArchived = isArchived
        try save { student.isArchived = wasArchived }
    }
}

// MARK: Order and names

extension String {
    /// The text without the spaces and line breaks around it.
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Alphabetical as people read it, "2de 9" before "2de 10". Namesakes keep a
/// fixed order.
func nameOrder(_ name: String, _ id: UUID, _ otherName: String, _ otherID: UUID) -> Bool {
    switch name.localizedStandardCompare(otherName) {
    case .orderedAscending: true
    case .orderedDescending: false
    case .orderedSame: id.uuidString < otherID.uuidString
    }
}

extension Sequence<Student> {
    func sortedByName() -> [Student] {
        sorted { nameOrder($0.fullName, $0.id, $1.fullName, $1.id) }
    }
}

/// The classes then the groups to show, by name, without the archived ones.
@MainActor
func activeOwners(classes: [SchoolClass], groups: [StudentGroup]) -> [SequenceOwner] {
    classes.filter { !$0.isGone && !$0.isArchived }.map(SequenceOwner.schoolClass).sortedByName()
        + groups.filter { !$0.isGone && !$0.isArchived }.map(SequenceOwner.group).sortedByName()
}

extension SequenceOwner {
    var id: UUID {
        switch self {
        case .schoolClass(let schoolClass): schoolClass.id
        case .group(let group): group.id
        }
    }

    var name: String {
        switch self {
        case .schoolClass(let schoolClass): schoolClass.name
        case .group(let group): group.name
        }
    }
}

extension Sequence<SequenceOwner> {
    func sortedByName() -> [SequenceOwner] {
        sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
    }
}
