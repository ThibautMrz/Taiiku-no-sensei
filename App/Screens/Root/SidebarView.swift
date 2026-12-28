import SwiftData
import SwiftUI

/// The sections of the app, then the classes and groups with what they do now.
struct SidebarView: View {
    @Bindable var selection: AppSelection
    /// Given again when the day changes.
    let today: Date

    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    // Only counted, so that the activities follow the sequences.
    @Query private var allSequences: [TeachingSequence]
    @Query private var allSessions: [ClassSession]

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    init(selection: AppSelection, today: Date) {
        self.selection = selection
        self.today = today
    }

    var body: some View {
        let _ = (allSequences.count, allSessions.count)
        let owners = activeOwners(classes: classes, groups: groups)
        List(selection: $selection.sidebarItem) {
            Section {
                ForEach(AppSection.allCases, id: \.self) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .frame(minHeight: 44)
                        // One element, or its symbol would be another one.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(section.title)
                        .accessibilityIdentifier(section.identifier)
                        .tag(SidebarItem.section(section))
                }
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
        return VStack(alignment: .leading, spacing: 2) {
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
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("sidebar-\(owner.name)")
    }
}
