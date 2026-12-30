import Foundation

// The texts of the attendance board. A letter is enough to understand a mark,
// and each mark also has the words that VoiceOver reads.

/// What a cell shows. `mark` is nil when the student was not in the session.
/// A session that is not validated never shows a presence: it would only be the
/// default, not a real call.
public func cellText(_ mark: AttendanceMark?, isValidated: Bool) -> String {
    guard let mark else { return "–" }
    return switch (mark.status, mark.forgotKit) {
    case (.absent, _): "A"
    case (.exempt, false): "D"
    case (.exempt, true): "D + O"
    case (.present, true): "O"
    case (.present, false): isValidated ? "✓" : ""
    }
}

/// One word for a mark, where there is room for it. "Non inscrit" when the student
/// was not in the session.
public func markWord(_ mark: AttendanceMark?) -> String {
    guard let mark else { return "Non inscrit" }
    return switch (mark.status, mark.forgotKit) {
    case (.absent, _): "Absent"
    case (.exempt, false): "Dispensé"
    case (.exempt, true): "Dispensé + oubli"
    case (.present, true): "Oubli"
    case (.present, false): "Présent"
    }
}

/// "dont 2 oublis", under the number of students who are present. Nil for none.
public func presentKitsText(_ count: Int) -> String? {
    count > 0 ? "dont \(count) \(count > 1 ? "oublis" : "oubli")" : nil
}

/// The same mark in words. A cancelled session counts as one that is not validated.
public func cellWords(_ mark: AttendanceMark?, isValidated: Bool, isCancelled: Bool = false) -> String {
    let isValidated = isValidated && !isCancelled
    let notValidated = isCancelled ? "séance annulée" : "séance non validée"
    guard let mark else { return "non inscrit" }
    if mark == AttendanceMark() && !isValidated { return notValidated }
    let status =
        switch mark.status {
        case .present: "présent"
        case .absent: "absent"
        case .exempt: "dispensé"
        }
    return [status, mark.forgotKit ? "oubli de matériel" : nil, isValidated ? nil : notValidated]
        .compactMap { $0 }.joined(separator: ", ")
}

/// "2 abs. · 1 oubli · dispense", empty when there is nothing to tell.
public func totalsText(_ totals: AttendanceTotals) -> String {
    [
        totals.absences > 0 ? "\(totals.absences) abs." : nil,
        forgottenKitsText(totals),
        totals.exemptions > 0 ? "dispense" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
}

/// "2 A · 1 O · D", the same with the letters of the marks, where the words do not fit.
public func totalsLetters(_ totals: AttendanceTotals) -> String {
    [
        totals.absences > 0 ? "\(totals.absences) A" : nil,
        totals.forgottenKits > 0 ? "\(totals.forgottenKits) O" : nil,
        totals.exemptions > 0 ? "D" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
}

/// "2 absences, 1 oubli, dispense".
public func totalsWords(_ totals: AttendanceTotals) -> String {
    let parts = [
        totals.absences > 0 ? "\(totals.absences) \(totals.absences > 1 ? "absences" : "absence")" : nil,
        forgottenKitsText(totals),
        totals.exemptions > 0 ? "dispense" : nil,
    ].compactMap { $0 }
    return parts.isEmpty ? "aucune absence, aucun oubli" : parts.joined(separator: ", ")
}

private func forgottenKitsText(_ totals: AttendanceTotals) -> String? {
    let count = totals.forgottenKits
    return count > 0 ? "\(count) \(count > 1 ? "oublis" : "oubli")" : nil
}

/// "Aucune séance à valider", "1 séance à valider", "3 séances à valider".
public func sessionsToValidateText(_ count: Int) -> String {
    count == 0 ? "Aucune séance à valider" : "\(count) \(count > 1 ? "séances" : "séance") à valider"
}
