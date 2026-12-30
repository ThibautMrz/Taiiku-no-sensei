import SenseiCore
import SwiftData
import SwiftUI

/// What the school has.
struct EquipmentView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [EquipmentItem]
    @State private var edited: Edited?

    private enum Edited: Identifiable {
        case new
        case item(EquipmentItem)

        var id: String {
            switch self {
            case .new: "new"
            case .item(let item): item.id.uuidString
            }
        }
    }

    init() {}

    var body: some View {
        let shown = items.sortedByName()
        NavigationStack {
            List {
                Section {
                    if !shown.contains(where: { !$0.isArchived }) {
                        Text("Aucun matériel. Ajoute ce que tu utilises en cours.")
                            .foregroundStyle(Theme.quietText.color)
                    }
                    ForEach(shown.filter { !$0.isArchived }, id: \.id) { row($0) }
                    Button {
                        edited = .new
                    } label: {
                        Label("Ajouter du matériel", systemImage: "plus")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("add-item")
                }
                if shown.contains(where: \.isArchived) {
                    Section {
                        ForEach(shown.filter(\.isArchived), id: \.id) { row($0) }
                    } header: {
                        SectionTitle("Archivé")
                    }
                }
            }
            .navigationTitle("Matériel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
        .sheet(item: $edited) { edited in
            switch edited {
            case .new: ItemEditorView(item: nil)
            case .item(let item): ItemEditorView(item: item)
            }
        }
    }

    private func row(_ item: EquipmentItem) -> some View {
        Button {
            edited = .item(item)
        } label: {
            HStack {
                Text(item.name).foregroundStyle(Color.primary)
                Spacer()
                Text("× \(item.quantity)").foregroundStyle(Theme.quietText.color)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(item.name), \(item.quantity)")
        .accessibilityIdentifier("item-\(item.name)")
    }
}

extension Sequence<EquipmentItem> {
    func sortedByName() -> [EquipmentItem] {
        filter { !$0.isGone }.sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
    }
}

private struct ItemEditorView: View {
    let item: EquipmentItem?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var quantity: Int
    @State private var isArchived: Bool
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false

    init(item: EquipmentItem?) {
        self.item = item
        _name = State(initialValue: item?.name ?? "")
        _quantity = State(initialValue: item?.quantity ?? 1)
        _isArchived = State(initialValue: item?.isArchived ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom", text: $name)
                        .submitLabel(.done)
                        .accessibilityIdentifier("item-name")
                    Stepper("Quantité : \(quantity)", value: $quantity, in: 0...500)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("item-quantity")
                }
                if item != nil {
                    Section {
                        Toggle("Archivé", isOn: $isArchived)
                        Button("Supprimer", role: .destructive) { isConfirmingDeletion = true }
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("delete-item")
                    } footer: {
                        Text("Archivé, il reste dans les séances déjà préparées.")
                            .foregroundStyle(Theme.quietText.color)
                    }
                }
            }
            .navigationTitle(item == nil ? "Nouveau matériel" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: item == nil ? "Ajouter" : "Enregistrer", isDisabled: name.trimmed.isEmpty,
                    id: "save-item", cancel: { dismiss() }, action: save)
            }
        }
        .alert("Supprimer ce matériel ?", isPresented: $isConfirmingDeletion) {
            Button("Supprimer", role: .destructive) {
                guard let item else { return }
                attemptFromAlert($saveFailed) {
                    try SenseiStore(context: context).delete(item)
                    dismiss()
                }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Il disparaît aussi de toutes les séances.")
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func save() {
        let store = SenseiStore(context: context)
        let saved = attempt($saveFailed) {
            if let item {
                try store.update(item, name: name, quantity: quantity, isArchived: isArchived)
            } else {
                try store.createItem(named: name, quantity: quantity)
            }
        }
        if saved { dismiss() }
    }
}

/// What a session needs. Each change is saved at once.
struct SessionEquipmentView: View {
    private let session: ClassSession

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [EquipmentItem]
    // Only counted, so that the quantities left follow each change.
    @Query private var allBookings: [EquipmentBooking]
    @State private var isAdding = false
    @State private var saveFailed = false

    init(session: ClassSession) { self.session = session }

    var body: some View {
        let _ = allBookings.count
        let store = SenseiStore(context: context)
        let bookings = session.isGone ? [] : session.bookingsByName
        // One archived since stays, so that it can be taken off.
        let shown = items.sortedByName().filter { item in
            !item.isArchived || bookings.contains { $0.item?.id == item.id }
        }
        NavigationStack {
            List {
                Section {
                    ForEach(shown, id: \.id) { item in
                        row(item, booked: bookings.first { $0.item?.id == item.id }?.quantity ?? 0, store)
                    }
                    Button {
                        isAdding = true
                    } label: {
                        Label("Ajouter à l’inventaire", systemImage: "plus")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("add-item")
                } footer: {
                    Text(
                        session.isGone || session.time == nil
                            ? "Sans horaire, l’appli ne compare pas avec les autres séances."
                            : "Les autres séances aux mêmes heures sont déduites."
                    )
                    .foregroundStyle(Theme.quietText.color)
                }
            }
            .navigationTitle("Matériel de la séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }.accessibilityIdentifier("close-equipment")
                }
            }
        }
        .sheet(isPresented: $isAdding) { ItemEditorView(item: nil) }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func row(_ item: EquipmentItem, booked: Int, _ store: SenseiStore) -> some View {
        let available = store.available(item, for: session)
        return Stepper(
            value: Binding(
                get: { booked },
                set: { quantity in attempt($saveFailed) { try store.book(quantity, of: item, for: session) } }),
            in: 0...500
        ) {
            VStack(alignment: .leading, spacing: 2) {
                Text(booked > 0 ? "\(item.name) × \(booked)" : item.name)
                    .fontWeight(booked > 0 ? .semibold : .regular)
                Text(available == 1 ? "1 disponible" : "\(available) disponibles")
                    .font(.footnote)
                    .foregroundStyle(booked > available ? Theme.absent.text.color : Theme.quietText.color)
                if booked > available {
                    Label("Pas assez de matériel", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.absent.text.color)
                }
            }
        }
        .frame(minHeight: 48)
        .accessibilityIdentifier("book-\(item.name)")
    }
}
