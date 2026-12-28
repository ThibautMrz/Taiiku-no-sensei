import Combine
import SenseiCore
import SwiftData
import SwiftUI

/// What is under the tabs: the sequence of the class or group, then its
/// attendance board, or the list of students while there is no sequence. A
/// sequence picked by hand stays until the next day, or until another class is
/// chosen.
struct ClassContentView: View {
    let owner: SequenceOwner
    @Bindable var selection: AppSelection
    @Binding var markMemory: MarkMemory
    let open: (RosterSheet) -> Void

    // A query, so that the screen follows the sequences created and deleted.
    @Query private var allSequences: [TeachingSequence]
    @Environment(\.scenePhase) private var scenePhase
    /// Read again when the app comes back and when the day changes.
    @State private var today = Date.now

    init(
        owner: SequenceOwner, selection: AppSelection, markMemory: Binding<MarkMemory>,
        open: @escaping (RosterSheet) -> Void
    ) {
        self.owner = owner
        self.selection = selection
        _markMemory = markMemory
        self.open = open
    }

    private var sequences: [TeachingSequence] {
        allSequences.filter { !$0.isGone && $0.owner?.id == owner.id }.sortedByStart()
    }

    var body: some View {
        let listed = sequences
        let pickedID = selection.sequence.id(on: today, calendar: .current)
        let shown =
            listed.first { $0.id == pickedID }
            ?? listed.current(on: today, calendar: .current)
        VStack(spacing: 0) {
            SequenceHeaderView(owner: owner, sequences: listed, shown: shown) {
                selection.pickSequence($0, shown: shown?.id, today: today)
            }
            Divider()
            Group {
                if let shown {
                    BoardView(
                        owner: owner, sequence: shown, today: today, choice: $selection.session,
                        markMemory: $markMemory, open: open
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
}

extension PersistentModel {
    /// Deleted, so its values can no longer be read. A screen can be drawn once
    /// more between a deletion and the update of its list.
    var isGone: Bool {
        isDeleted || modelContext == nil
    }
}
