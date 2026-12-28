import SenseiCore
import SwiftData
import SwiftUI

/// The attendance board of a sequence. Reads the data into one snapshot, again
/// after each change.
struct BoardView: View {
    let owner: SequenceOwner
    let sequence: TeachingSequence
    /// Given again when the day changes.
    let today: Date
    /// The session chosen by hand today. Without one, that of the day is shown.
    @Binding var choice: DayChoice
    @Binding var markMemory: MarkMemory
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    // Queries, so that the board follows the students and sessions added elsewhere,
    // and the exemptions changed in the card shown above it.
    @Query private var allStudents: [Student]
    @Query private var allSessions: [ClassSession]
    @Query private var allExemptions: [Exemption]
    /// Changes when the snapshot has to be made again.
    @State private var revision = 0

    init(
        owner: SequenceOwner, sequence: TeachingSequence, today: Date, choice: Binding<DayChoice>,
        markMemory: Binding<MarkMemory>, open: @escaping (RosterSheet) -> Void
    ) {
        self.owner = owner
        self.sequence = sequence
        self.today = today
        _choice = choice
        _markMemory = markMemory
        self.open = open
    }

    var body: some View {
        let _ = (revision, allStudents.count, allSessions.count, exemptionDays)
        Group {
            if sequence.isGone {
                Color.clear
            } else {
                BoardContentView(
                    snapshot: BoardSnapshot(
                        sequence: sequence, store: SenseiStore(context: context), today: today),
                    today: today, owner: owner, choice: $choice, markMemory: $markMemory, open: open,
                    onChange: { revision += 1 })
            }
        }
    }

    /// Reading the dates makes the board follow an exemption that changes.
    private var exemptionDays: [Date] {
        allExemptions.filter { !$0.isGone }.flatMap { [$0.startDate, $0.endDate] }
    }
}

/// What the cells of the board can ask, with the ids of the student and session.
struct BoardActions {
    let select: @MainActor (_ sessionID: UUID) -> Void
    let toggleAbsence: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let toggleKit: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let setStatus: @MainActor (AttendanceStatus, _ studentID: UUID, _ sessionID: UUID) -> Void
    let openCard: @MainActor (_ studentID: UUID) -> Void
    let rename: @MainActor (_ studentID: UUID) -> Void
    let setArchived: @MainActor (Bool, _ studentID: UUID) -> Void
}

/// The board itself: all the sessions side by side, or one at a time on a
/// narrow screen and with very large text.
private struct BoardContentView: View {
    let snapshot: BoardSnapshot
    let today: Date
    let owner: SequenceOwner
    @Binding var choice: DayChoice
    /// What a second tap on "Absent" gives back. Only "Absent" and the states of
    /// the long press change the mark of an absent student.
    @Binding var markMemory: MarkMemory
    let open: (RosterSheet) -> Void
    /// Called after each attempt to change the data, even a failed one.
    let onChange: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// 100 at the default text size.
    @ScaledMetric private var textSize: CGFloat = 100
    /// Once shown, the line of the late sessions stays: validating the last one
    /// must not move the students under the finger.
    @State private var keepsLateLine: Bool
    @State private var isConfirmingUpcoming = false
    @State private var saveFailed = false

    init(
        snapshot: BoardSnapshot, today: Date, owner: SequenceOwner, choice: Binding<DayChoice>,
        markMemory: Binding<MarkMemory>, open: @escaping (RosterSheet) -> Void, onChange: @escaping () -> Void
    ) {
        self.snapshot = snapshot
        self.today = today
        _choice = choice
        _markMemory = markMemory
        self.owner = owner
        self.open = open
        self.onChange = onChange
        _keepsLateLine = State(initialValue: snapshot.lateCount > 0)
    }

    private func choose(_ sessionID: UUID?) {
        choice = DayChoice(sessionID, on: today)
    }

    var body: some View {
        Group {
            if snapshot.rows.isEmpty {
                // Tells how to add students.
                RosterListView(owner: owner, open: open)
            } else if let index = snapshot.selectedIndex(
                chosen: choice.id(on: today, calendar: .current))
            {
                GeometryReader { geometry in
                    board(index, width: geometry.size.width)
                }
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
        .onChange(of: snapshot.lateCount) { _, count in
            if count > 0 { keepsLateLine = true }
        }
    }

    @ViewBuilder
    private func board(_ index: Int, width: CGFloat) -> some View {
        let session = snapshot.sessions[index]
        let metrics = BoardMetrics(
            scale: textSize / 100, width: width, sessionCount: snapshot.sessions.count)
        let showsGrid = metrics.fits && !typeSize.isAccessibilitySize && verticalSizeClass != .compact
        VStack(spacing: 0) {
            BackupReminderLine(today: today) { open(.backup) }
            if snapshot.lateCount > 0 {
                lateLine(selectedID: session.id)
                Divider()
            } else if keepsLateLine {
                noLateLine
                Divider()
            }
            if showsGrid {
                BoardGridView(
                    snapshot: snapshot, selectedIndex: index, metrics: metrics,
                    canEditStudents: canEditStudents, actions: actions)
            } else {
                SessionEntryView(
                    snapshot: snapshot, selectedIndex: index, canEditStudents: canEditStudents,
                    actions: actions)
            }
            Divider()
            footer(session, isWide: showsGrid)
        }
        .alert("Cette séance est à venir. La valider quand même ?", isPresented: $isConfirmingUpcoming) {
            Button("Valider") { validate(session.id, fromAlert: true) }
            Button("Annuler", role: .cancel) {}
        }
        // The question was about the session shown before.
        .onChange(of: session.id) { isConfirmingUpcoming = false }
    }

    /// As high as `lateLine`, which it replaces.
    private var noLateLine: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text(sessionsToValidateText(0))
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal)
        .frame(minHeight: 44)
    }

    private func lateLine(selectedID: UUID) -> some View {
        Button {
            choose(snapshot.oldestLateID)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text(sessionsToValidateText(snapshot.lateCount))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primary)
                Spacer()
                if selectedID != snapshot.oldestLateID {
                    Text("Afficher").foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Color.orange.opacity(0.12))
        .accessibilityIdentifier("late-sessions")
    }

    // MARK: Validation

    private func footer(_ session: BoardSnapshot.Session, isWide: Bool) -> some View {
        HStack(spacing: 16) {
            if isWide {
                Text("✓ présent   A absent   O oubli   D dispensé")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                Text("Séance du \(session.fullDay)")
                    .font(.headline)
            }
            if session.isValidated {
                Label {
                    Text("Séance validée")
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                .font(.headline)
                .frame(maxWidth: isWide ? nil : .infinity, minHeight: 50)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("session-validated")
            } else {
                Button {
                    if session.isUpcoming {
                        isConfirmingUpcoming = true
                    } else {
                        validate(session.id, fromAlert: false)
                    }
                } label: {
                    Text("Valider la séance")
                        .font(.headline)
                        .frame(maxWidth: isWide ? nil : .infinity, minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("validate-session")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private func validate(_ sessionID: UUID, fromAlert: Bool) {
        // Stays on screen for the rest of the day.
        choose(sessionID)
        let work: @MainActor () throws -> Void = {
            guard let session = try store.session(sessionID) else { return }
            try store.validate(session)
        }
        if fromAlert {
            attemptFromAlert($saveFailed, work)
        } else {
            attempt($saveFailed, work)
        }
        onChange()
    }

    // MARK: Changes

    private var store: SenseiStore {
        SenseiStore(context: context)
    }

    /// As in the list of students: they are renamed and archived from their class.
    private var canEditStudents: Bool {
        if case .schoolClass = owner { true } else { false }
    }

    private var actions: BoardActions {
        BoardActions(
            select: { choose($0) },
            toggleAbsence: { studentID, sessionID in
                change(studentID, sessionID) {
                    try store.toggleAbsence(for: $0, in: $1, memory: &markMemory)
                }
            },
            toggleKit: { studentID, sessionID in
                change(studentID, sessionID) { try store.toggleKit(for: $0, in: $1) }
            },
            setStatus: { status, studentID, sessionID in
                change(studentID, sessionID) { student, session in
                    let mark = store.mark(for: student, in: session) ?? AttendanceMark()
                    try store.setMark(mark.withStatus(status), for: student, in: session)
                    // Chosen by hand: a tap on "Absent" no longer has anything to give back.
                    markMemory.forget(studentID, in: sessionID)
                }
            },
            openCard: { studentID in
                attempt($saveFailed) {
                    if let student = try store.student(studentID) { open(.studentCard(student)) }
                }
            },
            rename: { studentID in
                attempt($saveFailed) {
                    if let student = try store.student(studentID) { open(.renameStudent(student)) }
                }
            },
            setArchived: { isArchived, studentID in
                attempt($saveFailed) {
                    guard let student = try store.student(studentID) else { return }
                    try store.setArchived(isArchived, for: student)
                }
                onChange()
            })
    }

    private func change(
        _ studentID: UUID, _ sessionID: UUID,
        _ work: @MainActor (Student, ClassSession) throws -> Void
    ) {
        attempt($saveFailed) {
            guard let student = try store.student(studentID), let session = try store.session(sessionID)
            else { return }
            try work(student, session)
        }
        // After a failure too, to show again what is really saved.
        onChange()
    }
}
