import SwiftData
import SwiftUI

/// The sections of the app, then the classes and groups with what they do now.
struct SidebarView: View {
    @Bindable var selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    /// Called after each tap on a line, even on the one already selected.
    let showNotebook: () -> Void
    let onChoose: () -> Void

    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    // Only counted, so that the activities follow the sequences.
    @Query private var allSequences: [TeachingSequence]
    @Query private var allSessions: [ClassSession]

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    init(selection: AppSelection, today: Date, showNotebook: @escaping () -> Void, onChoose: @escaping () -> Void) {
        self.selection = selection
        self.today = today
        self.onChoose = onChoose
        self.showNotebook = showNotebook
    }

    var body: some View {
        let _ = (allSequences.count, allSessions.count)
        let owners = activeOwners(classes: classes, groups: groups)
        List(selection: $selection.sidebarItem) {
            Section {
                ForEach(AppSection.allCases, id: \.self) { section in
                    line(.section(section)) {
                        Label(section.title, systemImage: section.systemImage)
                    }
                    .accessibilityLabel(section.title)
                    .accessibilityIdentifier(section.identifier)
                    .tag(SidebarItem.section(section))
                }
                Button(action: showNotebook) {
                    Label("Carnet", systemImage: "book.closed").frame(minHeight: 44)
                }
                .accessibilityIdentifier("section-notebook")
            }
            if !owners.isEmpty {
                Section {
                    ForEach(owners, id: \.id) { owner in
                        row(owner).tag(SidebarItem.owner(owner.id))
                    }
                } header: {
                    Text("Mes classes").foregroundStyle(Theme.quietText.color)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle(appName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ owner: SequenceOwner) -> some View {
        let activity = owner.currentActivity(on: today, calendar: .current) ?? ""
        return line(.owner(owner.id)) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if case .group = owner {
                        Image(systemName: "person.2").accessibilityHidden(true)
                    }
                    Text(owner.name).fontWeight(.semibold)
                }
                if !activity.isEmpty {
                    Text(activity).font(.subheadline)
                }
            }
        }
        .accessibilityIdentifier("sidebar-\(owner.name)")
    }

    /// A button, as the list says nothing when its selected line is tapped again.
    private func line(_ item: SidebarItem, @ViewBuilder label: () -> some View) -> some View {
        Button {
            selection.choose(item)
            onChoose()
        } label: {
            label()
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
