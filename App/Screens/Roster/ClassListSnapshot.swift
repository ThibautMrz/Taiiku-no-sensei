import Foundation
import SenseiCore

/// What the list of the classes shows, as plain values: the classes by level or
/// the groups, or what a search finds among those that are not archived.
struct ClassListSnapshot: Equatable, Sendable {
    /// One class or group.
    struct Line: Identifiable, Equatable, Sendable {
        let id: UUID
        let name: String
        /// "Volley-ball · Séance 3/6"
        let detail: String
        /// "28 élèves"
        let students: String
        let isGroup: Bool
    }

    struct Section: Identifiable, Equatable, Sendable {
        let title: String
        /// "2 classes"
        let count: String
        let lines: [Line]

        var id: String { title }
    }

    struct FoundStudent: Identifiable, Equatable, Sendable {
        let id: UUID
        let name: String
        let className: String
    }

    let sections: [Section]
    /// Only for a search.
    let students: [FoundStudent]

    var isEmpty: Bool { sections.isEmpty && students.isEmpty }

    /// The classes, or the groups with `ofGroups`.
    @MainActor
    init(owners: [SequenceOwner], ofGroups: Bool, today: Date, calendar: Calendar) {
        func line(_ owner: SequenceOwner) -> Line { Line(owner, today: today, calendar: calendar) }
        students = []
        if ofGroups {
            sections = [Section(title: "Groupes", groups: owners.filter(\.isGroup).map(line))]
                .compactMap { $0 }
        } else {
            sections = SchoolLevel.allCases.compactMap { level in
                let classes = owners.filter { owner in
                    if case .schoolClass(let schoolClass) = owner { schoolClass.level == level } else { false }
                }
                return Section(title: level.label, classes: classes.map(line))
            }
        }
    }

    /// What `query` finds, by any part of a name.
    @MainActor
    init(owners: [SequenceOwner], students: [Student], query: String, today: Date, calendar: Calendar) {
        let found = owners.filter { nameMatches($0.name, query) }
        func lines(ofGroups: Bool) -> [Line] {
            found.filter { $0.isGroup == ofGroups }.map { Line($0, today: today, calendar: calendar) }
        }
        sections = [
            Section(title: "Classes", classes: lines(ofGroups: false)),
            Section(title: "Groupes", groups: lines(ofGroups: true)),
        ].compactMap { $0 }
        self.students = students
            .filter { student in
                !student.isGone && !student.isArchived && student.schoolClass?.isArchived != true
                    && nameMatches(student.fullName, query)
            }
            .sortedByName()
            .map { FoundStudent(id: $0.id, name: $0.fullName, className: $0.schoolClass?.name ?? "") }
    }
}

extension ClassListSnapshot.Section {
    /// Nil without any class.
    fileprivate init?(title: String, classes lines: [ClassListSnapshot.Line]) {
        guard !lines.isEmpty else { return nil }
        self.init(title: title, count: "\(lines.count) \(lines.count > 1 ? "classes" : "classe")", lines: lines)
    }

    /// Nil without any group.
    fileprivate init?(title: String, groups lines: [ClassListSnapshot.Line]) {
        guard !lines.isEmpty else { return nil }
        self.init(title: title, count: "\(lines.count) \(lines.count > 1 ? "groupes" : "groupe")", lines: lines)
    }
}

extension ClassListSnapshot.Line {
    @MainActor
    fileprivate init(_ owner: SequenceOwner, today: Date, calendar: Calendar) {
        id = owner.id
        name = owner.name
        detail = owner.currentPlace(on: today, calendar: calendar) ?? "Aucune séquence"
        students = studentCount(owner.students.count { !$0.isGone && !$0.isArchived })
        isGroup = owner.isGroup
    }
}

extension SequenceOwner {
    var isGroup: Bool {
        if case .group = self { true } else { false }
    }

    /// Of the sequence and the session that the board shows first, such as
    /// "Volley-ball · Séance 3/6". Nil without a sequence.
    fileprivate func currentPlace(on today: Date, calendar: Calendar) -> String? {
        guard let sequence = sequences.filter({ !$0.isGone }).current(on: today, calendar: calendar) else {
            return nil
        }
        let dates = (sequence.sessions ?? []).filter { !$0.isGone }.map { $0.day.start(in: calendar) }.sorted()
        guard let index = defaultSessionIndex(dates: dates, today: today, calendar: calendar) else {
            return sequence.activity
        }
        return sessionPlaceText(activity: sequence.activity, number: index + 1, count: dates.count)
    }
}
