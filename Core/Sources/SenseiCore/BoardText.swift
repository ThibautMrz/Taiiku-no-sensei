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
    case (.exempt, true): "D O"
    case (.present, true): "O"
    case (.present, false): isValidated ? "✓" : ""
    }
}

/// The same mark in words.
public func cellWords(_ mark: AttendanceMark?, isValidated: Bool) -> String {
    let notValidated = "séance non validée"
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
