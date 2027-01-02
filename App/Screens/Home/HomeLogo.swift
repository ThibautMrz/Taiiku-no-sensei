import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The original file never leaves the picker. Store only a small, re-encoded
/// raster, without its original file name or photo metadata.
enum LogoFile {
    static func location() throws -> URL {
        try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("home-logo.png")
    }

    static func thumbnail(_ data: Data) throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 512,
        ]
        let buffer = NSMutableData()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let target = CGImageDestinationCreateWithData(buffer, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        CGImageDestinationAddImage(target, image, nil)
        guard CGImageDestinationFinalize(target) else { throw CocoaError(.fileWriteUnknown) }
        return buffer as Data
    }

    static func load(_ url: URL) async throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try await readFile(at: url, maximumSize: 10_000_000)
        guard data.count <= 10_000_000 else { throw FileTooLarge() }
        return try thumbnail(data)
    }
}

struct HomeLogo: View {
    @AppStorage("home.logo") private var revision = ""
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image, !revision.isEmpty {
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .frame(width: 64, height: 64)
                    .padding(4)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Logo de l’établissement")
            } else {
                Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            }
        }
        .task(id: revision) {
            guard !revision.isEmpty, let path = try? LogoFile.location() else { image = nil; return }
            image = UIImage(contentsOfFile: path.path)
        }
    }
}

struct HomeLogoControl: View {
    @AppStorage("home.logo") private var revision = ""
    @State private var choosing = false
    @State private var busy = false
    @State private var status = ""

    var body: some View {
        Section {
            if !revision.isEmpty { HomeLogo() }
            Button(revision.isEmpty ? "Choisir dans Fichiers" : "Remplacer le logo") {
                choosing = true
            }
            .accessibilityIdentifier("home-style-import")
            if !revision.isEmpty {
                Button("Retirer le logo", role: .destructive) {
                    do {
                        let file = try LogoFile.location()
                        if FileManager.default.fileExists(atPath: file.path) {
                            try FileManager.default.removeItem(at: file)
                        }
                        revision = ""
                        status = "Logo retiré."
                    } catch { status = "Impossible de retirer le logo." }
                }
            }
            if busy { ProgressView("Préparation du logo…") }
            if !status.isEmpty { Text(status).font(.subheadline) }
        } header: {
            Text("Logo de l’établissement")
        } footer: {
            Text("Image de 10 Mo maximum. La copie reste sur cet appareil, hors des sauvegardes de l’application.")
        }
        .disabled(busy)
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.image]) { result in
            Task { @MainActor in
                busy = true
                status = ""
                defer { busy = false }
                do {
                    let data = try await LogoFile.load(result.get())
                    try data.write(to: LogoFile.location(), options: [.atomic, .completeFileProtection])
                    revision = UUID().uuidString
                    status = "Logo enregistré."
                } catch is FileTooLarge {
                    status = "Choisis une image de 10 Mo maximum."
                } catch {
                    status = "Impossible d’importer cette image. Essaie un fichier PNG ou JPEG."
                }
            }
        }
    }
}
