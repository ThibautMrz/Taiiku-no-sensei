import SenseiCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Shows the recovery key of this device. Before the first backup, `confirm` is
/// given: the last group has to be typed again before going on.
struct RecoveryKeyView: View {
    let key: RecoveryKey
    let isBusy: Bool
    /// The slow work under way, in words.
    let activity: String?
    let confirm: (@MainActor () -> Void)?
    let cancel: @MainActor () -> Void

    @State private var typed = ""
    @State private var isWrong = false
    @State private var isCopied = false

    private static let minutesInPasteboard = 3

    init(
        key: RecoveryKey, isBusy: Bool, activity: String?, confirm: (@MainActor () -> Void)?,
        cancel: @escaping @MainActor () -> Void
    ) {
        self.key = key
        self.isBusy = isBusy
        self.activity = activity
        self.confirm = confirm
        self.cancel = cancel
    }

    var body: some View {
        Form {
            Section {
                keyText
                Button(action: copy) {
                    Label(
                        isCopied ? "Clé copiée" : "Copier la clé",
                        systemImage: isCopied ? "checkmark" : "doc.on.doc"
                    )
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("copy-key")
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        "Conserve cette clé hors de l’iPad. Sans elle, personne ne peut ouvrir tes "
                            + "sauvegardes sur un autre appareil."
                    )
                    .font(.body)
                    .foregroundStyle(Color.primary)
                    .accessibilityIdentifier("key-advice")
                    if isCopied {
                        Text("Elle reste \(Self.minutesInPasteboard) minutes dans le presse-papiers.")
                            .foregroundStyle(Theme.quietText.color)
                    }
                }
            }
            if confirm != nil { confirmationSection }
        }
        .navigationTitle("Clé de récupération")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(confirm != nil)
        .toolbar {
            if confirm != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler", action: cancel)
                        .disabled(isBusy)
                        .accessibilityIdentifier("cancel-step")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continuer", action: check)
                        .disabled(typed.isEmpty || isBusy)
                        .accessibilityIdentifier("confirm-key")
                }
            }
        }
    }

    /// Two lines of four groups, so that no group is cut on iPhone.
    private var keyText: some View {
        let groups = key.groups
        let half = groups.count / 2
        return Text(
            groups.prefix(half).joined(separator: "-") + "-\n" + groups.suffix(half).joined(separator: "-")
        )
        .font(.system(.title2, design: .monospaced).weight(.semibold))
        .lineLimit(2)
        .minimumScaleFactor(0.4)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .accessibilityLabel(Text(key.text).speechSpellsOutCharacters())
        .accessibilityIdentifier("recovery-key")
    }

    private var confirmationSection: some View {
        Section {
            TextField("Dernier groupe de la clé", text: $typed)
                .font(.system(.body, design: .monospaced))
                .keyTyping()
                .frame(minHeight: 44)
                .onSubmit(check)
                .onChange(of: typed) { isWrong = false }
                .accessibilityIdentifier("last-group")
            if isWrong {
                KeyError("Ce n'est pas le dernier groupe de la clé.")
            }
            if let activity { ProgressView(activity) }
        } header: {
            Text("Note la clé, puis tape son dernier groupe de 4 caractères").textCase(nil)
                .foregroundStyle(Theme.quietText.color)
        }
    }

    private func check() {
        guard !isBusy, !typed.isEmpty else { return }
        if key.endsWith(group: typed) {
            confirm?()
        } else {
            isWrong = true
        }
    }

    /// On this device only, and not for long.
    private func copy() {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: key.text]],
            options: [
                .localOnly: true,
                .expirationDate: Date.now.addingTimeInterval(Double(Self.minutesInPasteboard) * 60),
            ])
        isCopied = true
    }
}

/// Asks for the key of a file made with another one.
struct RecoveryKeyEntryView: View {
    let request: KeyRequest
    /// Returns false when the key does not open the file.
    let open: @MainActor (RecoveryKey) async -> Bool
    let cancel: @MainActor () -> Void

    @State private var typed = ""
    @State private var problem: TypedKeyProblem?
    @State private var isOpening = false

    init(
        request: KeyRequest, open: @escaping @MainActor (RecoveryKey) async -> Bool,
        cancel: @escaping @MainActor () -> Void
    ) {
        self.request = request
        self.open = open
        self.cancel = cancel
    }

    var body: some View {
        Form {
            Section {
                TextField("XXXX-XXXX-XXXX-…", text: $typed, axis: .vertical)
                    .font(.system(.body, design: .monospaced))
                    .keyTyping()
                    .lineLimit(1...3)
                    .frame(minHeight: 44)
                    .onChange(of: typed) { problem = nil }
                    .accessibilityLabel("Clé de récupération du fichier")
                    .accessibilityIdentifier("file-key")
                if let problem { KeyError(problem.message) }
                if isOpening { ProgressView("Contrôle du fichier…") }
            } header: {
                Text(reason).textCase(nil)
                    .foregroundStyle(Theme.quietText.color).accessibilityIdentifier("key-reason")
            } footer: {
                Text(
                    "Tape ou colle la clé de récupération de l'appareil qui a créé le fichier. "
                        + "Les tirets et les majuscules ne comptent pas."
                )
                .foregroundStyle(Theme.quietText.color)
            }
        }
        .navigationTitle("Clé du fichier")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler", action: cancel)
                    .accessibilityIdentifier("cancel-step")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Ouvrir", action: tryKey)
                    .disabled(typed.isEmpty || isOpening)
                    .accessibilityIdentifier("open-file")
            }
        }
    }

    private var reason: String {
        switch request {
        case .noDeviceKey: "Cet appareil n'a pas encore de clé"
        case .otherKey: "Ce fichier a été créé avec une autre clé"
        case .unreadableDeviceKey: "La clé de cet appareil n'a pas pu être lue"
        }
    }

    private func tryKey() {
        guard let key = RecoveryKey(text: typed) else {
            problem = .incomplete
            return
        }
        isOpening = true
        Task {
            let isRight = await open(key)
            isOpening = false
            if !isRight { problem = .wrong }
        }
    }
}

private struct KeyError: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(Theme.absent.text.color)
            // One element: otherwise the icon has this identifier too.
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("key-error")
            .onAppear { AccessibilityNotification.Announcement(text).post() }
    }
}

extension View {
    /// A key is neither a word nor a sentence.
    fileprivate func keyTyping() -> some View {
        autocorrectionDisabled()
            .textInputAutocapitalization(.characters)
            .keyboardType(.asciiCapable)
    }
}
