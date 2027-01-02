import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum HomePalette: String, CaseIterable {
    case lagoon = "Lagon"
    case forest = "Forêt"
    case twilight = "Crépuscule"

    var accent: Theme.Pair {
        switch self {
        case .lagoon: Theme.link
        case .forest: Theme.present
        case .twilight: Theme.exempt
        }
    }

    static let names = ["Bleu", "Menthe", "Lilas", "Pêche", "Rose", "Turquoise", "Or", "Indigo"]

    func shade(_ slot: Int) -> Color {
        let swatches: [UInt32]
        switch self {
        case .lagoon: swatches = [0x93C5FD, 0x79E1B7, 0xD5A5FD, 0xFFBF89, 0xFFA8CB, 0x72DBE6, 0xF9DA72, 0xA7AEFF]
        case .forest: swatches = [0x82B2CC, 0x84C39F, 0xC4A0C8, 0xE69969, 0xDB8A90, 0x54B3AB, 0xDDAD4B, 0x8B93C1]
        case .twilight: swatches = [0x6CA4FC, 0x52DCB1, 0xB87BFF, 0xFF9861, 0xFF68AA, 0x21CBDB, 0xFFCA32, 0x7E7CFE]
        }
        let hex = swatches.indices.contains(slot) ? swatches[slot] : swatches[0]
        return Color(uiColor: UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            let strength: CGFloat = dark ? 0.32 : 0.48
            func component(_ shift: UInt32) -> CGFloat {
                let channel = CGFloat((hex >> shift) & 255) / 255
                return channel * strength + (dark ? 0 : 1 - strength)
            }
            return UIColor(red: component(16), green: component(8), blue: component(0), alpha: 1)
        })
    }
}

struct HomeAppearance: View {
    let owners: [SequenceOwner]

    @AppStorage("home.palette") private var palette = HomePalette.lagoon
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Palette de l’accueil") {
                    ForEach(HomePalette.allCases, id: \.self) { option in
                        Button {
                            palette = option
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(option.rawValue).foregroundStyle(Color.primary)
                                    Spacer()
                                    if palette == option {
                                        Image(systemName: "checkmark").foregroundStyle(option.accent.text.color)
                                    }
                                }
                                HStack(spacing: 4) {
                                    ForEach(0..<8, id: \.self) { index in
                                        Capsule().fill(option.shade(index)).frame(height: 17)
                                    }
                                }
                            }
                        }
                        .accessibilityLabel(option.rawValue)
                        .accessibilityAddTraits(palette == option ? .isSelected : [])
                        .accessibilityIdentifier("home-palette-\(option.rawValue)")
                    }
                }
                HomeLogoControl()
                if !owners.isEmpty {
                    Section("Couleurs des classes et groupes") {
                        ForEach(owners, id: \.id) { owner in
                            Picker(selection: color(for: owner)) {
                                Text("Automatique").tag(Int?.none)
                                ForEach(HomePalette.names.indices, id: \.self) { index in
                                    Text(HomePalette.names[index]).tag(Optional(index))
                                }
                            } label: {
                                HStack {
                                    Circle().fill(palette.shade(owner.homeSlot)).frame(width: 20, height: 20)
                                    Text(owner.name)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Personnaliser l’accueil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }.accessibilityIdentifier("home-style-done")
                }
            }
            .alert("Couleur non enregistrée", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
        }
        .tint(palette.accent.text.color)
    }

    private func color(for owner: SequenceOwner) -> Binding<Int?> {
        Binding {
            owner.homeColorChoice
        } set: { choice in
            do { try SenseiStore(context: context).setColor(choice, of: owner) }
            catch { failed = true }
        }
    }
}
