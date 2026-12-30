import Foundation
import SenseiCore

/// The sequences of the classes and groups shown, by what is left of them.
struct SequenceListSnapshot {
    enum State: CaseIterable { case current, coming, finished }

    struct Session: Identifiable, Equatable {
        let id: UUID
        let number: Int
        let day: SchoolDay
        /// Its objective, or "Séance 3".
        let title: String
        let isValidated: Bool
        let isCancelled: Bool
    }

    struct Item: Identifiable, Equatable {
        let id: UUID
        let ownerID: UUID
        /// "Volley-ball · 2de 2"
        let title: String
        /// "Construire une attaque". Empty without one.
        let subtitle: String
        let days: String
        let state: State
        let sessions: [Session]
        /// Those that are over, as the days pass.
        let doneCount: Int
        var progress: Double { sessions.isEmpty ? 0 : Double(doneCount) / Double(sessions.count) }
    }

    let items: [Item]

    @MainActor
    init(classes: [SchoolClass], groups: [StudentGroup], today: SchoolDay) {
        items = activeOwners(classes: classes, groups: groups).flatMap { owner in
            owner.sequences.filter { !$0.isGone }.sortedByStart().compactMap { sequence in
                let sessions = (sequence.sessions ?? []).filter { !$0.isGone }.inOrder()
                guard let first = sessions.first?.day, let last = sessions.last?.day else { return nil }
                return Item(
                    id: sequence.id, ownerID: owner.id, title: "\(sequence.activity) · \(owner.name)",
                    subtitle: sequence.title == sequence.activity ? "" : sequence.title,
                    days: first == last ? first.weekdayTitle : periodTitle(from: first, to: last),
                    state: today < first ? .coming : last < today ? .finished : .current,
                    sessions: sessions.enumerated().map { index, session in
                        Session(
                            id: session.id, number: index + 1, day: session.day,
                            title: session.objective.isEmpty ? "Séance \(index + 1)" : session.objective,
                            isValidated: session.isValidated, isCancelled: session.isCancelled)
                    },
                    doneCount: sessions.count { $0.day < today || $0.isValidated })
            }
        }
    }
}
