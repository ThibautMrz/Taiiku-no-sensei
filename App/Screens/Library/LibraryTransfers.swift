import QuickLook
import SenseiCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LibraryPresentation: Identifiable {
    let id = UUID()
    let url: URL
}

/// Preview the verified file locally; ShareLink exposes only a copy selected
/// explicitly by the teacher. Temporary presentation copies are not library
/// records and are removed after the sheet closes; remaining copies are
/// collected at the next launch.
struct LibraryPreviewSheet: View {
    let presentation: LibraryPresentation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if QLPreviewController.canPreview(presentation.url as NSURL) {
                    LibraryQuickLook(url: presentation.url)
                } else {
                    ContentUnavailableView(
                        "Aperçu indisponible", systemImage: "doc",
                        description: Text("Tu peux partager une copie vers une application compatible."))
                }
            }
            .navigationTitle("Document local")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    ShareLink(item: presentation.url) {
                        Label("Partager une copie", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Partager une copie")
                }
            }
        }
    }
}

private struct LibraryQuickLook: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem {
            url as NSURL
        }
    }
}

private enum LibraryTransferDirection: Equatable {
    case importer, exporter
}

/// These are resource files, not a backup of the database. A folder import
/// matches only metadata already present, and does not create library records.
struct LibraryTransferView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var direction: LibraryTransferDirection = .importer
    @State private var folderPicker = false
    @State private var confirmExport = false
    @State private var busy = false
    @State private var work: Task<Void, Never>?
    @State private var notice: LibraryNotice?

    var body: some View {
        NavigationStack {
            Form {
                Section("Deux sauvegardes distinctes") {
                    Text("La sauvegarde chiffrée de l'app contient les fiches et leurs liens, pas les documents.")
                    Text("Exporte aussi les fichiers dans un dossier de ton choix. Ce dossier n'est pas chiffré : choisis un emplacement autorisé, sans partage public.")
                        .foregroundStyle(.secondary)
                }
                Section("Fichiers") {
                    Button { confirmExport = true } label: {
                        Label("Exporter les fichiers", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                    }
                    .disabled(busy)
                    Button {
                        direction = .importer
                        folderPicker = true
                    } label: {
                        Label("Remettre les fichiers d'un dossier", systemImage: "folder").frame(minHeight: 44)
                    }
                    Text("Après une restauration de sauvegarde, sélectionne le dossier Taiiku-Ressources. Les fichiers sont vérifiés par leur empreinte et rattachés aux fiches existantes.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if busy {
                        ProgressView("Vérification et copie…")
                        Button("Interrompre") { work?.cancel() }
                    }
                }
            }
            .navigationTitle("Fichiers de la bibliothèque")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(busy ? "Annuler" : "Fermer") { work?.cancel(); dismiss() }
                }
            }
            .confirmationDialog("Exporter des fichiers non chiffrés ?", isPresented: $confirmExport, titleVisibility: .visible) {
                Button("Choisir un dossier") {
                    direction = .exporter
                    folderPicker = true
                }
            } message: {
                Text("Une copie séparée des ressources sera créée dans le dossier choisi. Aucun envoi automatique.")
            }
            .fileImporter(isPresented: $folderPicker, allowedContentTypes: [.folder], onCompletion: selectedFolder)
            .libraryNotice($notice)
            .interactiveDismissDisabled(busy)
        }
        .onDisappear { work?.cancel() }
    }

    private func selectedFolder(_ result: Result<URL, Error>) {
        do {
            let folder = try result.get()
            let resources = try SenseiStore(context: context).libraryResources()
            let operation = direction
            busy = true
            work = Task {
                defer { busy = false }
                do {
                    if operation == .importer {
                        let report = try await LibraryFiles.current.importFiles(resources, from: folder)
                        try Task.checkCancellation()
                        notice = LibraryNotice("\(report.count) fichier(s) disponible(s), \(report.unavailable) à remettre. Aucune fiche ajoutée.")
                    } else {
                        let report = try await LibraryFiles.current.exportFiles(resources, to: folder)
                        try Task.checkCancellation()
                        notice = LibraryNotice("\(report.count) fichier(s) exporté(s), \(report.unavailable) indisponible(s). Dossier : \(report.folder.lastPathComponent).")
                    }
                } catch is CancellationError {
                    if operation == .importer {
                        notice = LibraryNotice("Import interrompu. Les fichiers déjà vérifiés sont disponibles.")
                    }
                } catch { notice = LibraryNotice(error) }
            }
        } catch { notice = LibraryNotice(error) }
    }
}
