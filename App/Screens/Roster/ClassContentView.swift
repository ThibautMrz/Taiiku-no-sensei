import Combine
import SenseiCore
import SwiftData
import SwiftUI

/// What is under the tabs: the sequence of the class or group, then its
/// attendance board, or the list of students while there is no sequence. A
/// sequence picked by hand stays until the next day, or until this view is made
/// again, for another class.
struct ClassContentView: View {
    let owner: SequenceOwner
    @Binding var markMemory: MarkMemory
    let open: (RosterSheet) -> Void

    // A query, so that the screen follows the sequences created and deleted.
    @Query private var allSequences: [TeachingSequence]
    @Environment(\.scenePhase) private var scenePhase
    @State private var picked = DayChoice()
    /// Read again when the app comes back and when the day changes.
    @State private var today = Date.now

    init(
        owner: SequenceOwner, markMemory: Binding<MarkMemory>, open: @escaping (RosterSheet) -> Void
    ) {
        self.owner = owner
        _markMemory = markMemory
        self.open = open
    }

    private var sequences: [TeachingSequence] {
        allSequences.filter { !$0.isGone && $0.owner?.id == owner.id }.sortedByStart()
    }

    var body: some View {
        let listed = sequences
        let shown =
            listed.first { $0.id == pickedID.wrappedValue }
            ?? listed.current(on: today, calendar: .current)
        VStack(spacing: 0) {
            SequenceHeaderView(owner: owner, sequences: listed, shown: shown, pickedID: pickedID)
            Divider()
            Group {
                if let shown {
                    BoardView(
                        owner: owner, sequence: shown, today: today, markMemory: $markMemory, open: open
                    )
                    .id(shown.id)
                } else {
                    RosterListView(owner: owner, open: open)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { today = .now }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                .receive(on: DispatchQueue.main)
        ) { _ in
            today = .now
        }
    }

    private var pickedID: Binding<UUID?> {
        let (picked, today) = ($picked, self.today)
        return Binding(
            get: { picked.wrappedValue.id(on: today, calendar: .current) },
            set: { picked.wrappedValue = DayChoice($0, on: today) })
    }
}

extension PersistentModel {
    /// Deleted, so its values can no longer be read. A screen can be drawn once
    /// more between a deletion and the update of its list.
    var isGone: Bool {
        isDeleted || modelContext == nil
    }
}
