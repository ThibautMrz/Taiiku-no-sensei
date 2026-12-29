import SenseiCore
import SwiftData
import SwiftUI

/// The first and last days of an exemption, new or existing, with the sessions
/// between them. Nothing else to fill in: the reason must never be written in the
/// app.
struct ExemptionEditorView: View {
    enum Mode {
        case add
        case edit(id: UUID, range: DayRange)
    }

    private let student: Student
    private let mode: Mode
    private let onSave: @MainActor () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var start: Date
    @State private var end: Date
    @State private var isSaved = false
    @State private var saveFailed = false

    init(student: Student, mode: Mode, onSave: @escaping @MainActor () -> Void) {
        self.student = student
        self.mode = mode
        self.onSave = onSave
        let range: DayRange? =
            switch mode {
            case .add: proposedExemption(from: AppClock.now, calendar: .current)
            case .edit(_, let range): range
            }
        _start = State(initialValue: range?.start ?? AppClock.now)
        _end = State(initialValue: range?.end ?? AppClock.now)
    }

    private var title: String {
        switch mode {
        case .add: "Nouvelle dispense"
        case .edit: "Modifier la dispense"
        }
    }

    var body: some View {
        // Nil when the end is before the start.
        let range = wholeDays(from: start, to: end, calendar: .current)
        NavigationStack {
            Form {
                Section { identity }
                Section {
                    DatePicker("Début", selection: $start, displayedComponents: .date)
                        .accessibilityIdentifier("exemption-start")
                    DatePicker("Fin incluse", selection: $end, displayedComponents: .date)
                        .accessibilityIdentifier("exemption-end")
                } header: {
                    header("Période")
                } footer: {
                    if range == nil {
                        Text("La fin est avant le début.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.absent.text.color)
                            .accessibilityIdentifier("end-before-start")
                    }
                }
                .frenchDates()
                Section { notes }
                if let range { sessions(in: range) }
            }
            .listSectionSpacing(.compact)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { saveButton(range) }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var identity: some View {
        HStack(spacing: 12) {
            if !typeSize.isAccessibilitySize {
                InitialsCircle(name: student.fullName, colors: Theme.exempt)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(student.fullName)
                    .font(.headline)
                if let className = student.schoolClass?.name {
                    Text(className)
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exemption-student")
    }

    /// Above the sessions, so that a long list never pushes them away.
    private var notes: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Les corrections faites à la main sont conservées.")
                .accessibilityIdentifier("corrections-kept")
            Text("N'écris pas le motif médical.")
                .accessibilityIdentifier("no-reason")
        }
        .font(.subheadline)
        .foregroundStyle(Theme.link.text.color)
        .listRowBackground(Theme.link.tint.color)
    }

    // MARK: Sessions

    private func sessions(in range: DayRange) -> some View {
        let sessions = ExemptionSession.list(
            for: student, in: range, store: SenseiStore(context: context), today: AppClock.now)
        return Section {
            if sessions.isEmpty {
                Text("Aucune séance dans cette période.")
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityIdentifier("no-concerned-session")
            }
            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                row(session)
                    .spoken(session.words, id: "concerned-\(index + 1)")
            }
        } header: {
            header("Séances concernées")
        }
    }

    private func row(_ session: ExemptionSession) -> some View {
        // Very large, the state no longer fits on the right.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(session.day)
                    .fontWeight(.semibold)
                Text(session.place)
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
                if session.keepsCorrection {
                    // Not a Label: in a list, its symbol takes a wide column.
                    HStack(spacing: 6) {
                        Image(systemName: "hand.raised")
                        Text("Correction gardée")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.forgottenKit.text.color)
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            StateChip(
                word: session.state, colors: session.isValidated ? Theme.present : Theme.link)
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .textCase(nil)
            .foregroundStyle(Theme.quietText.color)
    }

    // MARK: Saving

    /// Always on screen, whatever the number of sessions.
    private func saveButton(_ range: DayRange?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius)
        // The prominent style of the system is almost invisible once disabled.
        return Button {
            if let range { save(range) }
        } label: {
            Text(typeSize.isAccessibilitySize ? "Enregistrer" : "Enregistrer la dispense")
                .fontWeight(.semibold)
                .foregroundStyle(range == nil ? Theme.quietText.color : Color.white)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    range == nil ? Color(uiColor: .systemFill) : Theme.filledButton.color, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(range == nil)
        .accessibilityIdentifier("save-exemption")
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func save(_ range: DayRange) {
        // The sheet takes a moment to close: another tap has nothing left to do.
        guard !isSaved else { return }
        let store = SenseiStore(context: context)
        isSaved = attempt($saveFailed) {
            switch mode {
            case .add:
                try store.addExemption(range, to: student)
            case .edit(let id, _):
                guard let exemption = try store.exemption(id) else { return }
                try store.updateExemption(exemption, to: range)
            }
        }
        if isSaved {
            onSave()
            dismiss()
        }
    }
}
