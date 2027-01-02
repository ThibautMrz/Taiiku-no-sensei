import Foundation

// A student has one mark in a session, one result for a criterion in an assessment and
// one correction of the grade of a sequence. A sequence has one assessment for each
// moment. Two of them, as after a synchronisation of two devices, would count an
// absence twice.

extension BackupContent {
    /// The same data with one record for each thing recorded. The one kept does not
    /// depend on the order of the lists. The results of an assessment in double go to
    /// the one kept.
    public func withoutDuplicates() -> BackupContent {
        var content = self
        let extraMarks = duplicateMarkIDs(in: attendances)
        content.attendances.removeAll { extraMarks.contains($0.id) }

        func key(_ assessment: Assessment) -> [String] { [assessment.sequenceID.uuidString, assessment.moment.rawValue] }
        content.assessments = keepingOne(of: assessments, for: key, isBetter)
        let kept = Dictionary(content.assessments.map { (key($0), $0.id) }, uniquingKeysWith: { first, _ in first })
        let keptIDs = Dictionary(
            assessments.map { ($0.id, kept[key($0)] ?? $0.id) }, uniquingKeysWith: { first, _ in first })
        for index in content.results.indices {
            let old = content.results[index].assessmentID
            content.results[index].assessmentID = keptIDs[old] ?? old
        }
        content.results = keepingOne(
            of: content.results, for: { [$0.assessmentID, $0.criterionID, $0.studentID] }, isBetter)

        // Only the corrections: a student has as many other grades as needed.
        let corrections = keepingOne(
            of: grades.filter(\.isCorrection), for: { [$0.studentID, $0.sequenceID] }, isBetter)
        let correctionIDs = Set(corrections.map(\.id))
        content.grades.removeAll { $0.isCorrection && !correctionIDs.contains($0.id) }

        content.bookings = keepingOne(of: bookings, for: { [$0.sessionID, $0.itemID] }, isBetter)
        content.members = keepingOne(of: members, for: { [$0.sessionID, $0.studentID] }, isBetter)
        content.libraryUses = keepingOne(
            of: libraryUses, for: { [$0.itemID, $0.sequenceID, $0.sessionID] },
            { $0.id.uuidString < $1.id.uuidString })
        content.notebookPages = onePagePerSession().pages
        return content
    }

    /// Those of the lists where `withoutDuplicates` leaves something out. The pages of the
    /// notebook are not there: their texts are kept, and their drawings counted apart.
    var recordCount: Int { attendances.count + assessments.count + results.count + grades.count + bookings.count + members.count + libraryUses.count }
}

/// The marks to leave out so that each student has one in each session.
public func duplicateMarkIDs(in marks: [BackupContent.Attendance]) -> Set<UUID> {
    let kept = keepingOne(of: marks, for: { [$0.sessionID, $0.studentID] }, isBetter)
    return Set(marks.map(\.id)).subtracting(kept.map(\.id))
}

/// Told before a restore, so that nothing is left out in silence.
public func duplicateText(_ count: Int) -> String {
    count > 1
        ? "\(count) saisies en double dans ce fichier. L’appli garde une seule saisie à chaque fois."
        : "1 saisie en double dans ce fichier. L’appli garde une seule saisie."
}

/// In the order of the list.
private func keepingOne<Item: Identifiable, Key: Hashable>(
    of items: [Item], for key: (Item) -> Key, _ isBetter: (Item, Item) -> Bool
) -> [Item] where Item.ID == UUID {
    var best: [Key: Item] = [:]
    for item in items {
        guard let other = best[key(item)] else {
            best[key(item)] = item
            continue
        }
        if isBetter(item, other) { best[key(item)] = item }
    }
    return items.filter { best[key($0)]?.id == $0.id }
}

/// A mark set by hand comes before one written by the validation. Then the one that
/// tells the most: it is easier to see and to correct an absence in excess than one
/// that was lost.
private func isBetter(_ one: BackupContent.Attendance, _ other: BackupContent.Attendance) -> Bool {
    func rank(_ record: BackupContent.Attendance) -> [Int] {
        let status =
            switch record.status {
            case .absent: 2
            case .exempt: 1
            case .present: 0
            }
        return [record.isManual ? 1 : 0, status, record.forgotKit ? 1 : 0, record.isLateAddition ? 0 : 1]
    }
    let (first, second) = (rank(one), rank(other))
    return first == second
        ? one.id.uuidString < other.id.uuidString : second.lexicographicallyPrecedes(first)
}

/// A level comes before "not assessed".
private func isBetter(_ one: BackupContent.CriterionResult, _ other: BackupContent.CriterionResult) -> Bool {
    if (one.rank == nil) != (other.rank == nil) { return one.rank != nil }
    return one.id.uuidString < other.id.uuidString
}

/// One with a day comes first.
private func isBetter(_ one: BackupContent.Assessment, _ other: BackupContent.Assessment) -> Bool {
    if (one.day == nil) != (other.day == nil) { return one.day != nil }
    return one.id.uuidString < other.id.uuidString
}

/// The latest correction.
private func isBetter(_ one: BackupContent.Grade, _ other: BackupContent.Grade) -> Bool {
    one.day == other.day ? one.id.uuidString < other.id.uuidString : one.day > other.day
}

/// The larger quantity.
private func isBetter(_ one: BackupContent.EquipmentBooking, _ other: BackupContent.EquipmentBooking) -> Bool {
    one.quantity == other.quantity ? one.id.uuidString < other.id.uuidString : one.quantity > other.quantity
}

/// The one placed by hand, then the one in a team.
private func isBetter(_ one: BackupContent.TeamMember, _ other: BackupContent.TeamMember) -> Bool {
    if one.isPlacedByHand != other.isPlacedByHand { return one.isPlacedByHand }
    if (one.teamID == nil) != (other.teamID == nil) { return one.teamID != nil }
    return one.id.uuidString < other.id.uuidString
}
