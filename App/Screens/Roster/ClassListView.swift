import SenseiCore
import SwiftData
import SwiftUI

/// Every class and group, and the archives, with a search. A class opens its
/// board, a student their card.
struct ClassListView: View {
    let selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var students: [Student]
    // Only counted, so that the lines follow the sequences.
    @Query private var allSequences: [TeachingSequence]
    @Query private var allSessions: [ClassSession]
    @State private var part = Part.classes
    @State private var query = ""
    @State private var saveFailed = false

    private enum Part {
        case classes
        case groups
        case archives
    }

    init(selection: AppSelection, today: Date, open: @escaping (RosterSheet) -> Void) {
        self.selection = selection
        self.today = today
        self.open = open
    }

    private var isSearching: Bool { !query.trimmed.isEmpty }

    private var hasActiveClass: Bool { classes.contains { !$0.isGone && !$0.isArchived } }

    var body: some View {
        let _ = (allSequences.count, allSessions.count)
        List {
            Section {
                VStack(spacing: 12) {
                    ChoiceButtons(
                        [
                            Choice(value: Part.classes, title: "Classes", id: "list-classes"),
                            Choice(value: Part.groups, title: "Groupes", id: "list-groups"),
                            Choice(value: Part.archives, title: "Archives", id: "list-archives"),
                        ], selected: part
                    ) { part = $0 }
                    searchField
                }
                .listRowInsets(ChoiceButtons<Part>.rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            if part == .archives {
                archives
            } else if isSearching {
                results
            } else {
                everything
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
        .frame(maxWidth: 860)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Toutes les classes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { addMenu } }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var addMenu: some View {
        Menu {
            Button("Nouvelle classe", systemImage: "rectangle.stack.badge.plus") { open(.newClass) }
            Button("Nouveau groupe", systemImage: "person.2.badge.plus") { open(.newGroup) }
            Button("Ajouter une liste", systemImage: "list.clipboard") { open(.importStudents(nil)) }
                .disabled(!hasActiveClass)
        } label: {
            Label("Ajouter", systemImage: "plus")
                .labelStyle(.titleAndIcon)
        }
        .accessibilityIdentifier("list-add-menu")
    }

    // MARK: Search

    private var searchField: some View {
        // Very large, the whole sentence would be cut.
        let prompt = typeSize.isAccessibilitySize ? "Rechercher" : "Rechercher une classe ou un élève"
        return HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.quietText.color)
                .accessibilityHidden(true)
            TextField(
                "Rechercher une classe, un groupe ou un élève", text: $query,
                prompt: Text(prompt).foregroundStyle(Theme.quietText.color)
            )
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
            .frame(minHeight: 44)
            .accessibilityIdentifier("class-search")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.quietText.color)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Effacer la recherche")
                .accessibilityIdentifier("clear-search")
            }
        }
        .padding(.leading, 12)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private var results: some View {
        let found = ClassListSnapshot(
            owners: activeOwners(classes: classes, groups: groups), students: students, query: query,
            today: today, calendar: .current)
        lines(found.sections)
        if !found.students.isEmpty {
            Section {
                ForEach(found.students) { student in
                    studentButton(student)
                }
            } header: {
                header("Élèves", count: studentCount(found.students.count))
            }
        }
        if found.isEmpty {
            nothing("Aucun résultat. Ce qui est archivé se cherche dans Archives.", id: "no-result")
        }
    }

    private func studentButton(_ student: ClassListSnapshot.FoundStudent) -> some View {
        Button {
            attempt($saveFailed) {
                if let student = try SenseiStore(context: context).student(student.id) {
                    open(.studentCard(student))
                }
            }
        } label: {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize { InitialsCircle(name: student.name, colors: Theme.link) }
                texts(student.name, detail: student.className)
                Spacer(minLength: 0)
                chevron
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([student.name, student.className].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Ouvrir la fiche")
        .accessibilityIdentifier("found-\(student.name)")
    }

    // MARK: Classes and groups

    @ViewBuilder
    private var everything: some View {
        let isGroups = part == .groups
        let list = ClassListSnapshot(
            owners: activeOwners(classes: classes, groups: groups), ofGroups: isGroups, today: today,
            calendar: .current)
        lines(list.sections)
        if list.isEmpty {
            nothing(
                isGroups ? "Aucun groupe pour le moment." : "Aucune classe pour le moment.", id: "no-owner")
            Section {
                button(
                    isGroups ? "Créer un groupe" : "Créer une classe", detail: nil, image: "plus",
                    id: "list-create"
                ) { open(isGroups ? .newGroup : .newClass) }
            }
        }
        if !isGroups, hasActiveClass {
            Section {
                button(
                    "Ajouter une liste", detail: "Coller des noms ou ouvrir un fichier CSV",
                    image: "list.clipboard", id: "list-import"
                ) { open(.importStudents(nil)) }
            } header: {
                header("Importer", count: nil)
            }
        }
    }

    private func lines(_ sections: [ClassListSnapshot.Section]) -> some View {
        ForEach(sections) { section in
            Section {
                ForEach(section.lines) { lineButton($0) }
            } header: {
                header(section.title, count: section.count)
            }
        }
    }

    private func lineButton(_ line: ClassListSnapshot.Line) -> some View {
        let isLarge = typeSize.isAccessibilitySize
        // Very large, the number of students is under the rest.
        let layout =
            isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return Button {
            selection.openOwner(line.id)
        } label: {
            layout {
                if !isLarge {
                    SymbolCircle(
                        systemName: line.isGroup ? "person.2" : "figure.run",
                        colors: line.isGroup ? Theme.exempt : Theme.link)
                }
                texts(line.name, detail: line.detail.replacingOccurrences(of: "Séance ", with: "Séance\u{00A0}"))
                if !isLarge { Spacer(minLength: 0) }
                StateChip(
                    word: line.students.replacingOccurrences(of: " ", with: "\u{00A0}"),
                    colors: line.isGroup ? Theme.exempt : Theme.link)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(line.name), \(line.detail), \(line.students)")
        .accessibilityHint("Ouvrir le suivi")
        .accessibilityIdentifier("list-\(line.name)")
    }

    // MARK: Archives

    @ViewBuilder
    private var archives: some View {
        let kept = Archives(classes: classes, groups: groups, students: students, query: query.trimmed)
        if kept.isEmpty {
            nothing(isSearching ? "Aucun résultat dans les archives." : "Aucune archive.", id: "no-archive")
        } else {
            ArchivesSections(archives: kept, saveFailed: $saveFailed) { open(.studentCard($0)) }
        }
    }

    // MARK: Pieces

    private func header(_ title: String, count: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let count {
                Text(count)
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
            }
        }
        .textCase(nil)
    }

    private func texts(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .fontWeight(.semibold)
                .foregroundStyle(Color.primary)
            if !detail.isEmpty {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
            }
        }
        .multilineTextAlignment(.leading)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.quietText.color)
            .accessibilityHidden(true)
    }

    private func button(
        _ title: String, detail: String?, image: String, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize { SymbolCircle(systemName: image, colors: Theme.link) }
                texts(title, detail: detail ?? "")
                Spacer(minLength: 0)
                chevron
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func nothing(_ text: String, id: String) -> some View {
        Section {
            Text(text)
                .foregroundStyle(Theme.quietText.color)
                .accessibilityIdentifier(id)
        }
    }
}

/// Beside the tabs: the way to the list of all the classes.
struct AllClassesButton: View {
    let action: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // The words need room, and the tabs come first.
        let isWide = sizeClass == .regular && !typeSize.isAccessibilitySize
        let shape = RoundedRectangle(cornerRadius: 12)
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "list.bullet")
                if isWide { Text("Toutes les classes") }
            }
            .fontWeight(.semibold)
            .foregroundStyle(Theme.link.text.color)
            .padding(.horizontal, isWide ? 12 : 0)
            .frame(minWidth: 48, minHeight: 48)
            .background(Theme.link.tint.color, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Toutes les classes")
        .accessibilityIdentifier("all-classes")
        .padding(.leading, Theme.margin)
    }
}
