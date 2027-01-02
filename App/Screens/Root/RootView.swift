import Combine
import SenseiCore
import SwiftData
import SwiftUI

/// The whole window: tabs when it is narrow, a sidebar when it is wide. What must
/// survive the passage from one to the other is kept here, above both: what is
/// selected, the open sheet, and the memory of the marks.
struct RootView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: AppSelection
    @State private var columns: NavigationSplitViewVisibility
    /// Of a wide window, once it is known.
    @State private var windowSize = CGSize.zero
    @State private var notebook: NotebookRoute?
    @State private var sheet: RosterSheet?
    /// What a second tap on "Absent" gives back. Kept above the boards: they are
    /// made again each time another class, sequence or section is shown.
    @State private var markMemory = MarkMemory()
    /// Changes when a backup is restored. The restored objects have the ids of
    /// those before: without it, the screens would keep what they held of them.
    @State private var restoreCount = 0
    /// Read again when the app comes back and when the day changes.
    @State private var today = AppClock.now

    init() {
        let section = AppSection.first(for: ProcessInfo.processInfo.arguments)
        _selection = State(initialValue: AppSelection(section: section))
        _columns = State(initialValue: Self.columns(for: section))
    }

    var body: some View {
        // A real container, not a Group: the sheet stays open when what is below
        // goes from tabs to sidebar.
        ZStack {
            if sizeClass == .regular {
                wide
            } else {
                tabs
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            FieldBar { selection.fieldSession = FieldSession(id: $0) }.id(restoreCount)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let id = notebookSession {
                Button { notebook = .page(id) } label: {
                    Label("Carnet de la séance", systemImage: "pencil.and.list.clipboard")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .background(.bar)
                .accessibilityIdentifier("session-notebook")
            }
        }
        .fullScreenCover(item: $notebook) { route in
            switch route {
            case .index: NotebookIndexView()
            case .page(let id): NotebookPageView(sessionID: id)
            }
        }
        .sheet(item: $sheet) { sheetContent($0) }
        .followsReminders(selection: selection, today: today)
        .fullScreenCover(item: $selection.fieldSession) { field in
            FieldView(sessionID: field.id, selection: selection, today: today)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { today = AppClock.now }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                .receive(on: DispatchQueue.main)
        ) { _ in
            today = AppClock.now
        }
    }

    // The destination is owned by the originating tab, not by the board.
    private var notebookSession: UUID? {
        switch selection.section {
        case .home: selection.homeLessonID
        case .planning: selection.plannedSessionID
        case .activities: selection.activityLessonID
        default: nil
        }
    }

    // MARK: Narrow

    private var tabs: some View {
        TabView(selection: $selection.section) {
            ForEach(AppSection.allCases, id: \.self) { section in
                NavigationStack(path: path(of: section)) {
                    content(of: section)
                        .navigationDestination(for: ClassesPage.self) { _ in classList }
                }
                    .tabItem { Label(section.title, systemImage: section.systemImage) }
                    .tag(section)
            }
        }
    }

    // MARK: Wide

    private var wide: some View {
        NavigationSplitView(columnVisibility: $columns) {
            SidebarView(
                selection: selection, today: today, showNotebook: { notebook = .index },
                onChoose: { closeCoveringSidebar() }
            )
                .id(restoreCount)
                .navigationSplitViewColumnWidth(280)
        } detail: {
            // In the detail of a split view, a pushed page does not hold when the
            // line of the sidebar changes: the list takes the place of the board.
            NavigationStack {
                if selection.showsClassList {
                    classList.toolbar {
                        ToolbarItem(placement: .topBarLeading) { closeListButton }
                    }
                } else {
                    content(of: selection.section)
                }
            }
        }
        .background {
            GeometryReader { geometry in
                Color.clear.onChange(of: geometry.size, initial: true) { windowSize = $1 }
            }
            .ignoresSafeArea()
        }
        .environment(
            \.windowRoom, WindowRoom(size: windowSize, closeSidebar: { columns = .detailOnly })
        )
        // From tabs, this is the first time that there are columns.
        .onAppear { columns = Self.columns(for: selection.section) }
        .onChange(of: selection.section) { _, section in
            if section == .classes { columns = .detailOnly }
        }
        .onChange(of: selection.sidebarItem) { closeCoveringSidebar() }
    }

    /// In portrait the sidebar covers the screen that was just chosen.
    private func closeCoveringSidebar() {
        if windowSize.width < windowSize.height { columns = .detailOnly }
    }

    /// The board needs the whole width: the classes open without the sidebar,
    /// and the button of the system brings it back.
    private static func columns(for section: AppSection) -> NavigationSplitViewVisibility {
        section == .classes ? .detailOnly : .automatic
    }

    // MARK: Sections

    /// Only the classes have a page above their own: the list of all of them.
    private func path(of section: AppSection) -> Binding<[ClassesPage]> {
        guard section == .classes else { return .constant([]) }
        // Read here, so that this view is updated when the list opens.
        let pages = selection.classesPath
        return Binding(get: { pages }, set: { selection.classesPath = $0 })
    }

    private var classList: some View {
        ClassListView(selection: selection, today: today) { sheet = $0 }
            .id(restoreCount)
    }

    private var closeListButton: some View {
        Button {
            selection.classesPath = []
        } label: {
            Label("Retour", systemImage: "chevron.backward")
                .labelStyle(.titleAndIcon)
        }
        .accessibilityIdentifier("close-class-list")
    }

    @ViewBuilder
    private func content(of section: AppSection) -> some View {
        switch section {
        case .home:
            HomeView(selection: selection, today: today) { sheet = $0 }
                .id(restoreCount)
                .navigationTitle(section.title)
                .navigationBarTitleDisplayMode(.inline)
        case .planning:
            PlanningView(selection: selection, today: today) { sheet = $0 }
                .id(restoreCount)
        case .classes:
            ClassTabsView(
                selection: selection, today: today, restoreCount: restoreCount, markMemory: $markMemory
            ) { sheet = $0 }
        case .activities:
            SequenceListView(selection: selection, today: today) { sheet = $0 }
                .id(restoreCount)
        case .more:
            MoreView { sheet = $0 }
                .toolbar {
                    if sizeClass != .regular {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Carnet") { notebook = .index }
                                .accessibilityIdentifier("section-notebook")
                        }
                    }
                }
                .navigationTitle(section.title)
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Sheets

    @ViewBuilder
    private func sheetContent(_ sheet: RosterSheet) -> some View {
        switch sheet {
        case .newClass: ClassEditorView(schoolClass: nil) { showNew($0) }
        case .editClass(let schoolClass): ClassEditorView(schoolClass: schoolClass)
        case .newGroup: GroupEditorView(group: nil) { showNew($0) }
        case .editGroup(let group): GroupEditorView(group: group)
        case .addStudent(let schoolClass): StudentEditorView(mode: .add(schoolClass))
        case .renameStudent(let student): StudentEditorView(mode: .rename(student))
        case .studentCard(let student): StudentCardView(student: student)
        case .importStudents(let schoolClass): StudentImportView(schoolClass: schoolClass)
        case .newSequence(let owner):
            SequenceEditorView(mode: .create(owner)) {
                selection.pickSequence($0, shown: nil, today: today)
            }
        case .editSequence(let sequence): SequenceEditorView(mode: .edit(sequence))
        case .copySequence(let sequence): SequenceCopyView(sequence: sequence, today: today)
        case .newSession: SessionScheduleView(session: nil, today: today)
        case .moveSession(let session): SessionScheduleView(session: session, today: today)
        case .prepareSession(let session): SessionPreparationView(session: session)
        case .sessionEquipment(let session): SessionEquipmentView(session: session)
        case .report(let session): SessionReportView(session: session)
        case .assessment(let sequence): ClosableSheet { SequenceAssessmentView(sequence: sequence) }
        case .frameworks: ClosableSheet { FrameworkListView() }
        case .library: ClosableSheet { LibraryView() }
        case .sequenceDocuments(let sequence): ClosableSheet { LibraryLinksView(sequence: sequence) }
        case .sessionDocuments(let session): ClosableSheet { LibraryLinksView(session: session) }
        case .timetable: TimetableView(today: today)
        case .equipment: EquipmentView()
        case .archives: ArchivesView()
        case .backup: BackupView(onRestore: forgetReplacedData)
        case .lock: LockView()
        case .reminders: RemindersView()
        }
    }

    /// A class made at home opens too: its students are added there.
    private func showNew(_ ownerID: UUID) {
        selection.openOwner(ownerID)
    }

    /// The class shown stays the same one when it is in the backup, by its id.
    private func forgetReplacedData() {
        markMemory = MarkMemory()
        selection.forgetChoices()
        restoreCount += 1
    }
}
