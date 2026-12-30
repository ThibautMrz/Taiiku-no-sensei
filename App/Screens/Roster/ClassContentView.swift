import SenseiCore
import SwiftData
import SwiftUI

/// What is under the tabs: the sequence of the class or group, then its
/// attendance board, or the list of students while there is no sequence. A
/// sequence picked by hand stays until the next day, or until another class is
/// chosen.
struct ClassContentView: View {
    let owner: SequenceOwner
    let selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    @Binding var markMemory: MarkMemory
    let open: (RosterSheet) -> Void

    @Environment(\.scrollsBoardTop) private var scrollsBoardTop
    // A query, so that the screen follows the sequences created and deleted.
    @Query private var allSequences: [TeachingSequence]

    init(
        owner: SequenceOwner, selection: AppSelection, today: Date,
        markMemory: Binding<MarkMemory>, open: @escaping (RosterSheet) -> Void
    ) {
        self.owner = owner
        self.selection = selection
        self.today = today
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
        let header = SequenceHeaderView(
            owner: owner, sequences: listed, shown: shown,
            pick: { selection.pickSequence($0, shown: shown?.id, today: today) }, open: open)
        let isInBoard = scrollsBoardTop && shown != nil
        VStack(spacing: 0) {
            if !isInBoard {
                header
                Divider()
            }
            Group {
                if let shown {
                    BoardView(
                        owner: owner, sequence: shown, today: today, selection: selection,
                        markMemory: $markMemory, scrolledHeader: isInBoard ? AnyView(header) : nil, open: open
                    )
                    .id(shown.id)
                } else {
                    RosterListView(owner: owner, open: open)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
