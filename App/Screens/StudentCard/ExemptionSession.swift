import Foundation
import SenseiCore

/// A session between the two dates of an exemption, as the editor lists it.
struct ExemptionSession: Identifiable, Equatable, Sendable {
    let id: UUID
    /// "lun. 18 janv."
    let day: String
    /// "Volley-ball · Séance 2/6"
    let place: String
    let isValidated: Bool
    /// The mark was set by hand: the exemption leaves it as it is.
    let keepsCorrection: Bool
    /// All of it, for VoiceOver.
    let words: String

    var state: String { isValidated ? "Validée" : "Brouillon" }

    /// The sessions of the student on the days of `range`, from the first one:
    /// those of the class and groups, and those with a record of the student. A
    /// session validated without the student is left out, as the exemption
    /// changes nothing there.
    @MainActor
    static func list(
        for student: Student, in range: DayRange, store: SenseiStore, today: Date
    ) -> [ExemptionSession] {
        let calendar = store.calendar
        let records = Dictionary(
            (student.attendances ?? []).compactMap { record in
                record.session.map { ($0.id, record) }
            }, uniquingKeysWith: { first, _ in first })
        // The validation leaves an archived student out.
        let expected =
            student.isArchived
            ? []
            : student.owners.flatMap(\.sequences).flatMap { $0.sessions ?? [] }
                .filter { !$0.isValidated }
        let recorded = (student.attendances ?? []).compactMap(\.session)
        let byID = Dictionary(
            (expected + recorded).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sessions = byID.values
            .filter { range.contains(store.date(of: $0), calendar: calendar) }
            .sorted { ($0.day, $0.id.uuidString) < ($1.day, $1.id.uuidString) }

        var places: [UUID: String] = [:]
        for session in sessions where places[session.id] == nil {
            places.merge(session.sequence?.placeTexts ?? [:]) { first, _ in first }
        }
        return sessions.map { session in
            let place = places[session.id] ?? ""
            let date = store.date(of: session)
            let keepsCorrection = records[session.id]?.isManual ?? false
            return ExemptionSession(
                id: session.id, day: shortDayText(date, today: today, calendar: calendar),
                place: place, isValidated: session.isValidated, keepsCorrection: keepsCorrection,
                words: [
                    fullDayText(date, calendar: calendar), place,
                    session.isValidated ? "séance validée" : "brouillon",
                    keepsCorrection ? "correction gardée" : nil,
                ].compactMap { $0 }.joined(separator: ", "))
        }
    }
}
