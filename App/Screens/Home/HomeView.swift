import SenseiCore
import SwiftData
import SwiftUI

/// The first screen: the sessions of the week, those left to validate, and what
/// the app can do today. A tap on a session opens its board.
struct HomeView: View {
    let selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    // Only counted, so that the screen follows what is added and deleted elsewhere.
    @Query private var allSequences: [TeachingSequence]
    @Query private var allSessions: [ClassSession]

    @State private var showsAppearance = false
    @AppStorage("home.palette") private var palette = HomePalette.lagoon
    @Query private var schoolBreaks: [SchoolBreak]

    /// The late sessions shown before "Tout afficher".
    private let shortLateCount = 3

    init(selection: AppSelection, today: Date, open: @escaping (RosterSheet) -> Void) {
        self.selection = selection
        self.today = today
        self.open = open
    }

    var body: some View {
        let _ = (allSequences.count, allSessions.count)
        let home = HomeSnapshot(
            classes: classes, groups: groups, store: SenseiStore(context: context), today: today)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HomeBanner(
                    activity: home.bannerActivity(
                        on: home.day(picked: selection.homeDay(on: today, calendar: .current))))
                BackupReminderLine(today: today, hasData: home.hasData, isCard: true) { open(.backup) }
                if home.hasOwner {
                    if home.days.contains(where: { !$0.sessions.isEmpty }) {
                        TimelineView(.everyMinute) { _ in
                            HomeSchedule(
                                days: home.days, breaks: schoolBreaks, palette: palette,
                                next: home.nextLesson(at: AppClock.now, calendar: .current),
                                selection: selection)
                        }
                    }
                    tiles
                    week(home)
                    if !home.late.isEmpty { late(home.late) }
                } else {
                    tiles
                    firstClass(hasArchives: home.hasData)
                }
            }
            .padding(Theme.margin)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity)
        }
        .pageBackdrop()
        .navigationDestination(item: homeDestination) { id in
            SessionPlanView(sessionID: id, selection: selection, today: today, open: open)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Personnaliser l’accueil", systemImage: "paintpalette") { showsAppearance = true }
                    .accessibilityIdentifier("home-style")
            }
        }
        .sheet(isPresented: $showsAppearance) {
            HomeAppearance(owners: activeOwners(classes: classes, groups: groups))
        }
    }

    // Ignore a late pop from the discarded stack after opening the board.
    private var homeDestination: Binding<UUID?> {
        Binding(
            get: { selection.homeLessonID },
            set: { id in
                if selection.section == .home { selection.homeLessonID = id }
            })
    }

    // MARK: Tiles

    private var tiles: some View {
        // Very large, one under the other.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            tile("Classes et élèves", image: "person.2", colors: Theme.present, id: "tile-classes") {
                selection.showClassList()
            }
            tile("Sauvegarde", image: "externaldrive", colors: palette.accent, id: "tile-backup") {
                open(.backup)
            }
        }
        // The same height for both.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tile(
        _ title: String, image: String, colors: Theme.Pair, id: String, action: @escaping () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.tileRadius)
        return Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: image)
                    .font(.title2.weight(.medium))
                    .foregroundStyle(colors.text.color)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.center)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 88)
            .background(colors.tint.color, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(HomePress())
        .accessibilityIdentifier(id)
    }

    // MARK: Week

    @ViewBuilder
    private func week(_ home: HomeSnapshot) -> some View {
        let shown = home.day(picked: selection.homeDay(on: today, calendar: .current))
        VStack(alignment: .leading, spacing: 12) {
            title("Suivi par jour", image: "calendar")
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
            layout {
                ForEach(home.days) { day in
                    dayButton(day, isSelected: day.id == shown?.id)
                }
            }
            if let shown {
                Text(shown.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityIdentifier("home-day")
                if shown.sessions.isEmpty {
                    Text(shown.emptyText)
                        .foregroundStyle(Theme.quietText.color)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                        .padding(.horizontal, Theme.margin)
                        .background(card)
                        .accessibilityIdentifier("home-no-session")
                }
                ForEach(shown.sessions) { session in
                    sessionButton(session, title: session.ownerName, id: "home-session")
                }
            }
        }
    }

    private func dayButton(_ day: HomeSnapshot.Day, isSelected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        // Very large, the seven letters of a day are on one line.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 2))
        return Button {
            selection.pickHomeDay(day.id, today: today)
        } label: {
            layout {
                Text(day.weekday).font(.subheadline)
                Text(day.number).font(.headline)
                Circle()
                    .fill(day.sessions.isEmpty ? Color.clear : palette.accent.text.color)
                    .frame(width: 6, height: 6)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .fontWeight(day.isToday ? .bold : nil)
            .foregroundStyle(isSelected || day.isToday ? palette.accent.text.color : Color.primary)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(
                isSelected ? palette.accent.tint.color : Color(uiColor: .secondarySystemGroupedBackground),
                in: shape)
            .overlay {
                if isSelected { shape.strokeBorder(palette.accent.text.color, lineWidth: 1.5) }
            }
            .contentShape(shape)
        }
        .buttonStyle(HomePress())
        .accessibilityLabel(day.words)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("week-day-\(day.number)")
    }

    // MARK: Late sessions

    private func late(_ sessions: [HomeSnapshot.Session]) -> some View {
        let showsAllLate = selection.showsAllLate(on: today, calendar: .current)
        return VStack(alignment: .leading, spacing: 12) {
            title(sessionsToValidateText(sessions.count), image: "exclamationmark.circle")
            ForEach(showsAllLate ? sessions : Array(sessions.prefix(shortLateCount))) { session in
                sessionButton(session, title: "\(session.ownerName) · \(session.day)", id: "home-late")
            }
            if !showsAllLate && sessions.count > shortLateCount {
                Button {
                    selection.showAllLate(today: today)
                } label: {
                    Text("Tout afficher")
                        .foregroundStyle(palette.accent.text.color)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("show-all-late")
            }
        }
    }

    // MARK: Sessions

    private func sessionButton(
        _ session: HomeSnapshot.Session, title: String, id: String
    ) -> some View {
        Button {
            selection.openSession(
                session.id, of: session.sequenceID, ownerID: session.ownerID, today: today)
        } label: {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    SymbolCircle(
                        systemName: session.isGroup ? "person.2" : "figure.run", colors: Theme.exempt)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text(session.place.replacingOccurrences(of: "Séance ", with: "Séance\u{00A0}"))
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                    if let hours = session.hours {
                        Text(hours).font(.subheadline).foregroundStyle(Theme.quietText.color)
                    }
                    if session.isCancelled {
                        Label("Séance annulée", systemImage: "xmark.circle.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.absent.text.color)
                    }
                    if session.isLate { LateBadge().font(.footnote) }
                    if session.isValidated {
                        Label("Séance validée", systemImage: "checkmark.circle.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.present.text.color)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.quietText.color)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(card)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(words(session))
        .accessibilityHint("Ouvrir le suivi")
        .accessibilityIdentifier("\(id)-\(session.ownerName)-\(session.number)")
    }

    private func words(_ session: HomeSnapshot.Session) -> String {
        [
            session.ownerName, session.spokenDay, session.hours, session.place,
            session.isCancelled ? "annulée" : nil, session.isLate ? "à valider" : nil,
            session.isValidated ? "séance validée" : nil,
        ].compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: Without a class

    private func firstClass(hasArchives: Bool) -> some View {
        VStack(spacing: 12) {
            Text(
                hasArchives
                    ? "Tes classes sont dans les archives." : "Crée ta première classe pour commencer."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.quietText.color)
            Button("Créer une classe") { open(.newClass) }
                .buttonStyle(SenseiGlassButtonStyle(kind: .primary))
                .accessibilityIdentifier("home-create-class")
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(card)
    }

    // MARK: Pieces

    private var card: some View {
        RoundedRectangle(cornerRadius: Theme.cardRadius)
            .fill(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private func title(_ text: String, image: String) -> some View {
        Label {
            Text(text).foregroundStyle(Color.primary)
        } icon: {
            Image(systemName: image).foregroundStyle(palette.accent.text.color)
        }
        .font(.title3.weight(.semibold))
        .accessibilityAddTraits(.isHeader)
    }
}
