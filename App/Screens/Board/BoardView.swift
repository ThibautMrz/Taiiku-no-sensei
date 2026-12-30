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
    /// Holds the session chosen by hand today. Without one, that of the day is shown.
    let selection: AppSelection
    @Binding var markMemory: MarkMemory
    /// The header of the sequence, when it scrolls with the students. Nil when it is
    /// already above the board.
    let scrolledHeader: AnyView?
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
        owner: SequenceOwner, sequence: TeachingSequence, today: Date, selection: AppSelection,
        markMemory: Binding<MarkMemory>, scrolledHeader: AnyView?, open: @escaping (RosterSheet) -> Void
    ) {
        self.owner = owner
        self.sequence = sequence
        self.today = today
        self.selection = selection
        _markMemory = markMemory
        self.scrolledHeader = scrolledHeader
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
                    today: today, owner: owner, selection: selection, markMemory: $markMemory,
                    scrolledHeader: scrolledHeader, open: open,
                    onChange: { revision += 1 })
            }
        }
    }

    /// Reading the dates makes the board follow an exemption that changes.
    private var exemptionDays: [SchoolDay] {
        allExemptions.filter { !$0.isGone }.flatMap { [$0.startDay, $0.endDay] }
    }
}

/// What the cells of the board can ask, with the ids of the student and session.
struct BoardActions {
    let select: @MainActor (_ sessionID: UUID) -> Void
    /// A tap on a mark, in any session.
    let choose: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let toggleAbsence: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let toggleKit: @MainActor (_ studentID: UUID, _ sessionID: UUID) -> Void
    let setStatus: @MainActor (AttendanceStatus, _ studentID: UUID, _ sessionID: UUID) -> Void
    let openCard: @MainActor (_ studentID: UUID) -> Void
    let rename: @MainActor (_ studentID: UUID) -> Void
    let setArchived: @MainActor (Bool, _ studentID: UUID) -> Void
}

/// The board itself: all the sessions side by side, with an inspector on the right,
/// or one at a time on a narrow screen and with very large text. A narrow screen
/// has a full table too, to read.
private struct BoardContentView: View {
    let snapshot: BoardSnapshot
    let today: Date
    let owner: SequenceOwner
    let selection: AppSelection
    /// What a second tap on "Absent" gives back. Only "Absent" and the states of
    /// the long press change the mark of an absent student.
    @Binding var markMemory: MarkMemory
    /// The header of the sequence, when it scrolls with the students. Nil when it is
    /// already above the board.
    let scrolledHeader: AnyView?
    let open: (RosterSheet) -> Void
    /// Called after each attempt to change the data, even a failed one.
    let onChange: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.windowRoom) private var windowRoom
    /// 100 at the default text size.
    @ScaledMetric private var textSize: CGFloat = 100
    /// Two lines of text and the space around them.
    @ScaledMetric private var lowValidationHeight: CGFloat = 54
    /// Once shown, the line of the late sessions stays: validating the last one
    /// must not move the students under the finger.
    @State private var keepsLateLine: Bool
    /// Nil until the teacher opens or closes the inspector.
    @AppStorage(BoardInspectorRoom.key) private var wantsInspector: Bool?
    /// The student touched in the full table, to find again in the list.
    @State private var studentFromTable: UUID?
    @State private var isConfirmingUpcoming = false
    @State private var saveFailed = false

    init(
        snapshot: BoardSnapshot, today: Date, owner: SequenceOwner, selection: AppSelection,
        markMemory: Binding<MarkMemory>, scrolledHeader: AnyView?, open: @escaping (RosterSheet) -> Void,
        onChange: @escaping () -> Void
    ) {
        self.snapshot = snapshot
        self.today = today
        self.selection = selection
        _markMemory = markMemory
        self.scrolledHeader = scrolledHeader
        self.owner = owner
        self.open = open
        self.onChange = onChange
        _keepsLateLine = State(initialValue: snapshot.lateCount > 0)
    }

    // The rows keep the actions they were first drawn with, so the day is read again
    // here: `today` could be that of the day before.
    private func choose(_ sessionID: UUID?) {
        selection.session = DayChoice(sessionID, on: AppClock.now)
    }

    private func chooseStudent(_ studentID: UUID) {
        selection.student = DayChoice(studentID, on: AppClock.now)
    }

    var body: some View {
        // Also read below, in a closure called later.
        let _ = (selection.student, selection.showsTable)
        Group {
            if snapshot.rows.isEmpty {
                // Tells how to add students.
                VStack(spacing: 0) {
                    if let scrolledHeader {
                        scrolledHeader
                        Divider()
                    }
                    RosterListView(owner: owner, open: open)
                }
            } else if let index = snapshot.selectedIndex(
                chosen: selection.session.id(on: today, calendar: .current))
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

    private func board(_ index: Int, width: CGFloat) -> some View {
        let session = snapshot.sessions[index]
        let count = snapshot.sessions.count
        let scale = textSize / 100
        let canShowGrid = !typeSize.isAccessibilitySize && verticalSizeClass != .compact
        let hasInspector = canShowGrid && showsInspector(width: width, scale: scale)
        let inspectorWidth = hasInspector ? BoardInspectorRoom.width(scale: scale) : 0
        let grid =
            canShowGrid
            ? BoardMetrics.board(scale: scale, width: width - inspectorWidth, sessionCount: count) : nil
        // Very large, the marks would not fit in a table.
        let canShowTable = grid == nil && !typeSize.isAccessibilitySize
        let showsTable = canShowTable && selection.showsTable
        let studentID = selection.student.id(on: today, calendar: .current)
        // The sidebar can be closed to make room for the inspector.
        let canInspect =
            canShowGrid
            && BoardInspectorRoom.fits(
                beside: max(width, windowRoom.size.width), scale: scale, sessionCount: count)

        return HStack(spacing: 0) {
            VStack(spacing: 0) {
                if scrolledHeader == nil {
                    BackupReminderLine(today: today) { open(.backup) }
                    if hasLateLine {
                        lateNotice(selectedID: session.id)
                        Divider()
                    }
                }
                if let grid {
                    BoardGridView(
                        snapshot: snapshot, selectedIndex: index, metrics: grid,
                        canEditStudents: canEditStudents, chosenStudentID: hasInspector ? studentID : nil,
                        actions: actions)
                    Divider()
                    gridFooter(session, width: width - inspectorWidth, hasInspector: hasInspector)
                } else if showsTable {
                    BoardGridView(
                        snapshot: snapshot, selectedIndex: index,
                        metrics: BoardMetrics(
                            scale: scale, width: width, sessionCount: count, style: .table),
                        canEditStudents: false, chosenStudentID: nil, actions: actions)
                    Divider()
                    // Low, the lines of the table need the room.
                    if verticalSizeClass == .compact {
                        legend.padding(.vertical, 2)
                    } else {
                        tableFooter
                    }
                } else {
                    SessionEntryView(
                        snapshot: snapshot, selectedIndex: index, canEditStudents: canEditStudents,
                        firstStudentID: studentFromTable,
                        // Used once: the list must not go back there later.
                        onShown: { studentFromTable = nil }, actions: actions
                    ) {
                        if let scrolledHeader { top(scrolledHeader, session: session) }
                    }
                    Divider()
                    Group {
                        if typeSize.isAccessibilitySize && verticalSizeClass == .compact {
                            // The note scrolls with the students, who need the room.
                            validationControl(session, isWide: false)
                        } else if typeSize.isAccessibilitySize {
                            validation(session)
                        } else {
                            lowValidation(session)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, verticalSizeClass == .compact ? 1 : 4)
                }
            }
            .frame(width: width - inspectorWidth)
            if hasInspector {
                BoardInspectorView(
                    snapshot: snapshot, selectedIndex: index,
                    row: snapshot.rows.first { $0.id == studentID }, actions: actions
                ) {
                    validation(session)
                }
                .frame(width: inspectorWidth)
            }
        }
        .toolbar {
            if canShowTable {
                ToolbarItem(placement: .topBarLeading) { tableButton(isOpen: showsTable) }
            }
            if canInspect {
                ToolbarItem(placement: .topBarTrailing) {
                    inspectorButton(isOpen: hasInspector, width: width, scale: scale)
                }
            }
        }
        .alert("Cette séance est à venir. La valider quand même ?", isPresented: $isConfirmingUpcoming) {
            Button("Valider") { validate(session.id, fromAlert: true) }
            Button("Annuler", role: .cancel) {}
        }
        // The question was about the session shown before.
        .onChange(of: session.id) { isConfirmingUpcoming = false }
    }

    // MARK: Inspector and full table

    /// Beside the sidebar, the inspector gives way as long as the board has no room
    /// for both.
    private func showsInspector(width: CGFloat, scale: CGFloat) -> Bool {
        (wantsInspector ?? BoardInspectorRoom.isOpenAtFirst(in: windowRoom.size))
            && BoardInspectorRoom.fits(
                beside: width, scale: scale, sessionCount: snapshot.sessions.count)
    }

    private func inspectorButton(isOpen: Bool, width: CGFloat, scale: CGFloat) -> some View {
        Button {
            wantsInspector = !isOpen
            if !isOpen
                && !BoardInspectorRoom.fits(
                    beside: width, scale: scale, sessionCount: snapshot.sessions.count)
            {
                windowRoom.closeSidebar()
            }
        } label: {
            Label(
                isOpen ? "Masquer l’inspecteur" : "Afficher l’inspecteur", systemImage: "sidebar.trailing")
        }
        .accessibilityIdentifier("inspector-toggle")
    }

    private func tableButton(isOpen: Bool) -> some View {
        Button(isOpen ? "Jour" : "Tableau") {
            studentFromTable = nil
            selection.showsTable = !isOpen
        }
        .accessibilityHint(isOpen ? "Voir la séance choisie" : "Voir toutes les séances")
        .accessibilityIdentifier("table-toggle")
    }

    private var tableFooter: some View {
        VStack(spacing: 2) {
            legend
            Text("Touche une case pour ouvrir ce jour et corriger.")
                .font(.footnote)
                .foregroundStyle(Theme.quietText.color)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var legend: some View {
        Text("✓ présent   A absent   O oubli   D dispensé")
            .font(.subheadline)
            .foregroundStyle(Theme.quietText.color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityHidden(true)
    }

    private var hasLateLine: Bool { snapshot.lateCount > 0 || keepsLateLine }

    @ViewBuilder
    private func lateNotice(selectedID: UUID) -> some View {
        if snapshot.lateCount > 0 { lateLine(selectedID: selectedID) } else { noLateLine }
    }

    /// What scrolls away above the students: the header of the sequence, with the late
    /// sessions beside it, or under it when the text is very large.
    private func top(_ header: AnyView, session: BoardSnapshot.Session) -> some View {
        let isLarge = typeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return VStack(spacing: 0) {
            BackupReminderLine(today: today) { open(.backup) }
            layout {
                header.frame(maxWidth: .infinity)
                if hasLateLine {
                    lateNotice(selectedID: session.id)
                        .fixedSize(horizontal: !isLarge, vertical: false)
                        .clipShape(RoundedRectangle(cornerRadius: isLarge ? 0 : Theme.cardRadius))
                        .padding(.trailing, isLarge ? 0 : 6)
                }
            }
            if isLarge && verticalSizeClass == .compact { validationNote(session).padding(.horizontal) }
            Divider()
        }
    }

    /// As high as `lateLine`, which it replaces.
    private var noLateLine: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text(sessionsToValidateText(0))
                .fontWeight(.semibold)
                .foregroundStyle(Theme.quietText.color)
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
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Color.primary)
                Spacer()
                if selectedID != snapshot.oldestLateID {
                    Text("Afficher").foregroundStyle(Theme.link.text.color)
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

    @ViewBuilder
    private func gridFooter(
        _ session: BoardSnapshot.Session, width: CGFloat, hasInspector: Bool
    ) -> some View {
        if hasInspector {
            // The validation is in the inspector.
            legend
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 8)
        } else {
            HStack(spacing: 16) {
                if width >= 900 * textSize / 100 { legend }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Séance du \(session.fullDay)").font(.headline)
                    validationNote(session)
                }
                validationControl(session, isWide: true)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    /// The note above the button, in the inspector and under the list of a day. As
    /// high before the validation as after it.
    private func validation(_ session: BoardSnapshot.Session) -> some View {
        VStack(spacing: 4) {
            validationNote(session)
            validationControl(session, isWide: false)
        }
    }

    /// The same under the list of a phone, with the note inside the button: a line
    /// more for the students. VoiceOver reads the note as the value of the button: as an
    /// element of its own it would lie on the button, and a double tap would validate.
    /// On its side, all is on one line.
    private func lowValidation(_ session: BoardSnapshot.Session) -> some View {
        let isFlat = verticalSizeClass == .compact
        let layout = isFlat ? AnyLayout(HStackLayout(spacing: 16)) : AnyLayout(VStackLayout(spacing: 0))
        return Group {
            if session.isValidated || session.isCancelled {
                layout {
                    stateLabel(session)
                    if !isFlat { Spacer(minLength: 0) }
                    validationNote(session)
                }
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Button {
                    askToValidate(session)
                } label: {
                    layout {
                        Text("Valider la séance").font(.headline)
                        if !isFlat { Spacer(minLength: 0) }
                        noteLine(session)
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 7)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        Theme.filledButton.color, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Valider la séance")
                .accessibilityValue(noteText(session))
                .accessibilityIdentifier("validate-session")
            }
        }
        // The same before the validation as after it.
        .frame(height: isFlat ? max(lowValidationHeight * 0.82, 44) : lowValidationHeight)
    }

    private func noteText(_ session: BoardSnapshot.Session) -> String {
        if session.isCancelled { return "Les totaux excluent cette séance." }
        return session.isValidated
            ? "Les totaux comptent cette séance." : "Brouillon · Les totaux excluent cette séance."
    }

    private func validationNote(_ session: BoardSnapshot.Session) -> some View {
        noteLine(session)
            .foregroundStyle((session.isValidated ? Theme.quietText : Theme.link.text).color)
            .accessibilityIdentifier("validation-note")
    }

    private func noteLine(_ session: BoardSnapshot.Session) -> some View {
        Text(noteText(session))
            .font(.footnote)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
    }

    @ViewBuilder
    private func validationControl(_ session: BoardSnapshot.Session, isWide: Bool) -> some View {
        if session.isValidated || session.isCancelled {
            stateLabel(session)
                .frame(maxWidth: isWide ? nil : .infinity, minHeight: 50)
        } else {
            Button {
                askToValidate(session)
            } label: {
                Text("Valider la séance")
                    .font(.headline)
                    // Very large, on two lines rather than cut.
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: isWide ? nil : .infinity, minHeight: 30)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.filledButton.color)
            .controlSize(.large)
            .accessibilityIdentifier("validate-session")
        }
    }

    /// In place of the button, once there is nothing to validate.
    @ViewBuilder
    private func stateLabel(_ session: BoardSnapshot.Session) -> some View {
        if session.isCancelled {
            Label("Séance annulée", systemImage: "xmark.circle.fill")
                .font(.headline)
                .foregroundStyle(Theme.absent.text.color)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("session-cancelled")
        } else {
            validatedLabel
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("session-validated")
        }
    }

    private var validatedLabel: some View {
        Label {
            Text("Séance validée")
        } icon: {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.present.text.color)
        }
        .font(.headline)
    }

    private func askToValidate(_ session: BoardSnapshot.Session) {
        if session.isUpcoming {
            isConfirmingUpcoming = true
        } else {
            validate(session.id, fromAlert: false)
        }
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
            select: { sessionID in
                choose(sessionID)
                studentFromTable = nil
                closeTable()
            },
            choose: { studentID, sessionID in
                choose(sessionID)
                chooseStudent(studentID)
                studentFromTable = studentID
                closeTable()
            },
            toggleAbsence: { studentID, sessionID in
                chooseStudent(studentID)
                change(studentID, sessionID) {
                    try store.toggleAbsence(for: $0, in: $1, memory: &markMemory)
                }
            },
            toggleKit: { studentID, sessionID in
                chooseStudent(studentID)
                change(studentID, sessionID) { try store.toggleKit(for: $0, in: $1) }
            },
            setStatus: { status, studentID, sessionID in
                chooseStudent(studentID)
                change(studentID, sessionID) { student, session in
                    try store.setStatus(status, for: student, in: session)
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

    private func closeTable() {
        if selection.showsTable { selection.showsTable = false }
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
