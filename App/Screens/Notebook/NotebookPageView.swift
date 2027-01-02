import PencilKit
import SenseiCore
import SwiftData
import SwiftUI

struct NotebookPageView: View {
    let sessionID: UUID
    @Environment(\.dismiss) private var dismiss
    @Query private var sessions: [ClassSession]

    var body: some View {
        NavigationStack {
            if let session = sessions.first(where: { !$0.isGone && $0.id == sessionID }) {
                NotebookEditor(session: session)
            } else {
                ContentUnavailableView("Cette séance n’existe plus", systemImage: "calendar")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } }
                    }
            }
        }
        .interactiveDismissDisabled()
    }
}

private struct NotebookEditor: View {
    let session: ClassSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var draft: NotebookDraft?
    @State private var confirmLoss = false
    @State private var discard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(session.notebookTitle).font(.title2.bold())
                Text(session.notebookDate).font(.subheadline)
                if let draft { NotebookFields(draft: draft) }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Carnet de la séance")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fermer") {
                    if draft?.save() == false { confirmLoss = true } else { dismiss() }
                }
                .accessibilityIdentifier("notebook-close")
            }
        }
        .alert("Modifications non enregistrées", isPresented: $confirmLoss) {
            Button("Continuer à modifier", role: .cancel) {}
            Button("Quitter sans enregistrer", role: .destructive) {
                discard = true
                dismiss()
            }
        } message: { Text(draft?.failure ?? "") }
        .onAppear {
            if draft == nil { draft = NotebookDraft(session: session, store: SenseiStore(context: context)) }
        }
        .onChange(of: phase) { _, value in
            if value != .active { draft?.save() }
        }
        .onDisappear { if !discard { draft?.save() } }
    }
}

private struct NotebookFields: View {
    @ObservedObject var draft: NotebookDraft
    @FocusState private var editing: Bool
    @AppStorage("notebook.drawWithFinger") private var drawWithFinger = false

    var body: some View {
        Text("Notes").font(.headline)
        if draft.unreadable {
            Text(draft.text).textSelection(.enabled)
            ContentUnavailableView(
                "Dessin illisible", systemImage: "exclamationmark.triangle",
                description: Text("La page reste en lecture seule pour protéger le dessin d’origine.")
            )
        } else {
            TextEditor(text: $draft.text)
                .focused($editing)
                .frame(minHeight: 128)
                .padding(6)
                .scrollContentBackground(.hidden)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color(uiColor: .separator), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .accessibilityLabel("Notes de la séance")
                .accessibilityIdentifier("notebook-text")
            if let error = draft.failure {
                Label(error, systemImage: "exclamationmark.triangle")
                Button("Réessayer") { draft.save() }.frame(minHeight: 44)
            } else if draft.dirty {
                Label("Enregistrement…", systemImage: "clock")
            } else if !draft.text.isEmpty || draft.hasInk {
                Label("Enregistré", systemImage: "checkmark.circle")
                    .accessibilityIdentifier("notebook-saved")
            } else {
                Text("Page vide").accessibilityIdentifier("notebook-empty")
            }
            Text("Schéma").font(.headline)
            controls
            NotebookPaper(canvas: draft.canvas)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .frame(maxWidth: CGFloat(notebookPageWidth))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            Text(drawingHelp + " Pour supprimer la page, efface le texte et tous les traits.")
                .font(.footnote)
        }
    }

    private var drawingHelp: String {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return "Dessine au doigt." }
        return drawWithFinger
            ? "Dessine avec l’Apple Pencil ou le doigt."
            : "Dessine avec l’Apple Pencil. Pour utiliser le doigt, active « Dessiner au doigt »."
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 6) {
            if UIDevice.current.userInterfaceIdiom == .pad {
                Toggle("Dessiner au doigt", isOn: $drawWithFinger)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("notebook-finger")
                    .onChange(of: drawWithFinger, initial: true) { _, allow in
                        draft.canvas.drawingPolicy = allow ? .anyInput : .pencilOnly
                    }
            }
            Picker("Outil", selection: $draft.instrument) {
                ForEach(NotebookDraft.Instrument.allCases, id: \.self) { tool in
                    Text(tool.rawValue).tag(tool)
                }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
            HStack(spacing: 12) {
                ColorPicker("Couleur", selection: $draft.color, supportsOpacity: false)
                    .labelsHidden()
                    .frame(minWidth: 44, minHeight: 44)
                Button { draft.canvas.undoManager?.undo() } label: {
                    Label("Annuler le trait", systemImage: "arrow.uturn.backward")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityIdentifier("notebook-undo")
                Button { draft.canvas.undoManager?.redo() } label: {
                    Label("Rétablir le trait", systemImage: "arrow.uturn.forward")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityIdentifier("notebook-redo")
                if editing {
                    Button { editing = false } label: {
                        Label("Fermer le clavier", systemImage: "keyboard.chevron.compact.down")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            }
            .labelStyle(.iconOnly)
        }
    }
}
