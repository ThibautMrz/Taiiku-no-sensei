import Foundation

// A student has one mark in a session, and one result for a criterion in an
// assessment. Two of them, as after a synchronisation of two devices, would count
// an absence twice.

extension BackupContent {
    /// The same data with one record for each thing recorded. The one kept does not
    /// depend on the order of the lists.
    public func withoutDuplicates() -> BackupContent {
        var content = self
        content.attendances = keepingOne(of: attendances, for: { [$0.sessionID, $0.studentID] }, isBetter)
        content.results = keepingOne(
            of: results, for: { [$0.assessmentID, $0.criterionID, $0.studentID] }, isBetter)
        return content
    }
}

/// Told before a restore, so that nothing is left out in silence.
public func duplicateText(_ count: Int) -> String {
    count > 1
        ? "\(count) saisies en double. L’appli en garde une seule pour chaque élève et chaque séance."
        : "1 saisie en double. L’appli en garde une seule."
}

/// In the order of the list.
private func keepingOne<Item: Identifiable>(
    of items: [Item], for key: (Item) -> [UUID], _ isBetter: (Item, Item) -> Bool
) -> [Item] where Item.ID == UUID {
    var best: [[UUID]: Item] = [:]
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
