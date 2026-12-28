import SenseiCore
import SwiftData
import SwiftUI

/// The attendance board of a sequence. Reads the data into one snapshot, again
/// after each change.
struct BoardView: View {
    let owner: SequenceOwner
    let sequence: TeachingSequence
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    // Queries, so that the board follows the students and sessions added elsewhere.
    @Query private var allStudents: [Student]
    @Query private var allSessions: [ClassSession]
    /// Changes when the snapshot has to be made again.
    @State private var revision = 0

    init(owner: SequenceOwner, sequence: TeachingSequence, open: @escaping (RosterSheet) -> Void) {
        self.owner = owner
        self.sequence = sequence
        self.open = open
    }

    var body: some View {
        let _ = (revision, allStudents.count, allSessions.count)
        Group {
            if sequence.isGone {
                Color.clear
            } else {
                BoardContentView(
                    snapshot: BoardSnapshot(
                        sequence: sequence, store: SenseiStore(context: context), today: .now),
                    owner: owner, open: open, onChange: { revision += 1 })
            }
        }
        // The day may have changed since the app was last used.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { revision += 1 }
        }
    }
}

/// What the cells of the board can ask, with the ids of the student and session.
struct BoardActions {
    let select: @MainActor (_ sessionID: UUID) -> Void
    let toggleAbsence: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let toggleKit: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let setStatus: @MainActor (AttendanceStatus, _ studentID: UUID, _ sessionID: UUID) -> Void
    let rename: @MainActor (_ studentID: UUID) -> Void
    let setArchived: @MainActor (Bool, _ studentID: UUID) -> Void
}

/// The board itself: all the sessions side by side, or one at a time on a
/// narrow screen and with very large text.
private struct BoardContentView: View {
    let snapshot: BoardSnapshot
    let owner: SequenceOwner
    let open: (RosterSheet) -> Void
    /// Called after each attempt to change the data, even a failed one.
    let onChange: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// 100 at the default text size.
    @ScaledMetric private var textSize: CGFloat = 100
    /// The session chosen by hand. Until then, the one of the day is shown.
    @State private var chosenID: UUID?
    @State private var isConfirmingUpcoming = false
    @State private var saveFailed = false

    init(
        snapshot: BoardSnapshot, owner: SequenceOwner, open: @escaping (RosterSheet) -> Void,
        onChange: @escaping () -> Void
    ) {
        self.snapshot = snapshot
        self.owner = owner
        self.open = open
        self.onChange = onChange
    }

    var body: some View {
        Group {
            if snapshot.rows.isEmpty {
                // Tells how to add students.
                RosterListView(owner: owner, open: open)
            } else if let index = snapshot.selectedIndex(chosen: chosenID) {
                GeometryReader { geometry in
                    board(index, width: geometry.size.width)
                }
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    @ViewBuilder
    private func board(_ index: Int, width: CGFloat) -> some View {
        let session = snapshot.sessions[index]
        let metrics = BoardMetrics(
            scale: textSize / 100, width: width, sessionCount: snapshot.sessions.count)
        let showsGrid = metrics.fits && !typeSize.isAccessibilitySize && verticalSizeClass != .compact
        VStack(spacing: 0) {
            if snapshot.lateCount > 0 {
                lateLine(selectedID: session.id)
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
    }

    private func lateLine(selectedID: UUID) -> some View {
        Button {
            chosenID = snapshot.oldestLateID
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
        // Stays on screen, whatever day it is.
        chosenID = sessionID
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
            select: { chosenID = $0 },
            toggleAbsence: { studentID, sessionID in
                change(studentID, sessionID) { try store.toggleAbsence(for: $0, in: $1) }
            },
            toggleKit: { studentID, sessionID in
                change(studentID, sessionID) { try store.toggleKit(for: $0, in: $1) }
            },
            setStatus: { status, studentID, sessionID in
                change(studentID, sessionID) { student, session in
                    let mark = store.mark(for: student, in: session) ?? AttendanceMark()
                    try store.setMark(mark.withStatus(status), for: student, in: session)
                }
            },
            rename: { studentID in
                if let student = try? store.student(studentID) { open(.renameStudent(student)) }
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
