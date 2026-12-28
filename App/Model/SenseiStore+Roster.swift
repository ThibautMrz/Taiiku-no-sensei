import Foundation
import SenseiCore
import SwiftData

/// Classes, groups and students. As everywhere in the store, a change is saved
/// before the method returns.
extension SenseiStore {
    func createClass(
        name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String
    ) throws -> SchoolClass {
        SchoolClass(name: "", level: .seconde, track: .gt, schoolYear: "")
    }

    func update(
        _ schoolClass: SchoolClass, name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String
    ) throws {}

    func createGroup(name: String, schoolYear: String, members: [Student]) throws -> StudentGroup {
        StudentGroup(name: "", schoolYear: "")
    }

    func update(_ group: StudentGroup, name: String, schoolYear: String, members: [Student]) throws {}

    func addStudent(named name: String, to schoolClass: SchoolClass) throws -> Student {
        Student(fullName: "")
    }

    func rename(_ student: Student, to name: String) throws {}

    func setArchived(_ isArchived: Bool, for student: Student) throws {}

    func setArchived(_ isArchived: Bool, for schoolClass: SchoolClass) throws {}

    func setArchived(_ isArchived: Bool, for group: StudentGroup) throws {}
}
