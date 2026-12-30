import SenseiCore
import SwiftData
import SwiftUI
import UIKit

/// The session on the field: the phase under way in large letters, and what is needed
/// at once. "Réduire" leaves the timer going.
struct FieldView: View {
    let sessionID: UUID
    let selection: AppSelection
    let today: Date

    private enum Sheet: Identifiable {
        case teams(ClassSession)
        case report(ClassSession)
        case assessment(TeachingSequence)

        var id: String {
            switch self {
            case .teams: "teams"
            case .report: "report"
            case .assessment: "assessment"
            }
        }
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allSessions: [ClassSession]
    @State private var sheet: Sheet?
    @State private var isConfirmingEnd = false
    @State private var saveFailed = false

    init(sessionID: UUID, selection: AppSelection, today: Date) {
        self.sessionID = sessionID
        self.selection = selection
        self.today = today
    }

    var body: some View {
        let session = allSessions.first { !$0.isGone && $0.id == sessionID }
        NavigationStack {
            Group {
                if let session, let sequence = session.sequence, let owner = sequence.owner {
                    content(session, sequence, owner)
                } else {
                    ContentUnavailableView("Cette séance n’existe plus", systemImage: "calendar")
                }
            }
            .navigationTitle("Mode terrain")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Réduire") { dismiss() }.accessibilityIdentifier("reduce-field")
                }
            }
        }
        // The screen stays on while the timer is read from far away.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(item: $sheet, onDismiss: closeOnceEnded) { sheet in
            switch sheet {
            case .teams(let session): TeamsView(session: session)
            case .report(let session): SessionReportView(session: session)
            case .assessment(let sequence): ClosableSheet { SequenceAssessmentView(sequence: sequence) }
            }
        }
        .alert("Terminer la séance ?", isPresented: $isConfirmingEnd) {
            Button("Terminer") { end() }.accessibilityIdentifier("confirm-end")
            Button("Continuer", role: .cancel) {}
        } message: {
            Text("Le chronomètre s’arrête. Le suivi reste à valider.")
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func content(
        _ session: ClassSession, _ sequence: TeachingSequence, _ owner: SequenceOwner
    ) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    SymbolCircle(systemName: "figure.run", colors: Theme.exempt)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sequence.activity).font(.headline)
                        Text(owner.name).font(.subheadline).foregroundStyle(Theme.quietText.color)
                    }
                    Spacer(minLength: 0)
                    if !session.place.isEmpty { Badge(text: session.place, colors: Theme.exempt) }
                }
                .padding(12)
                .background(card)
                if let clock = session.clock {
                    // Made again each second, from dates only.
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        timer(clock, session, now: AppClock.now)
                    }
                    controls(clock, session)
                }
                shortcuts(session, sequence, owner)
                if !session.notes.isEmpty {
                    Text(session.notes)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.link.tint.color, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
                }
                Button {
                    isConfirmingEnd = true
                } label: {
                    Text("Terminer et faire le bilan").fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(SenseiGlassButtonStyle(kind: .primary))
                .disabled(session.clock == nil)
                .accessibilityIdentifier("end-session")
            }
            .padding(Theme.margin)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .pageBackdrop()
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: Theme.cardRadius).fill(Color(uiColor: .secondarySystemGroupedBackground))
    }

    // MARK: Timer

    private func timer(_ clock: FieldClock, _ session: ClassSession, now: Date) -> some View {
        let phases = session.phaseDrafts
        let phase = phases.indices.contains(clock.phase) ? phases[clock.phase] : nil
        let minutes = phase?.durationMinutes ?? 0
        let seconds = minutes > 0 ? clock.remaining(ofMinutes: minutes, at: now) : clock.elapsed(at: now)
        let isLate = minutes > 0 && seconds < 0
        let detail =
            minutes == 0 ? "écoulées" : isLate ? "de plus que prévu" : "restantes sur \(durationText(minutes))"
        return VStack(spacing: 8) {
            if !phases.isEmpty {
                Badge(text: "Phase \(min(clock.phase + 1, phases.count)) sur \(phases.count)", colors: Theme.exempt)
                    .accessibilityIdentifier("field-phase")
            }
            Text(phase?.title ?? "Séance en cours")
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("field-title")
            if let details = phase?.details, !details.isEmpty {
                Text(details).font(.body).foregroundStyle(Theme.quietText.color).multilineTextAlignment(.center)
            }
            Text(clockText(seconds))
                .font(.system(size: 84, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(isLate ? Theme.absent.text.color : Theme.link.text.color)
                .accessibilityIdentifier("field-time")
            Text(clock.isPaused ? "En pause" : detail)
                .foregroundStyle(Theme.quietText.color)
                .accessibilityIdentifier("field-detail")
            if minutes > 0 {
                ProgressView(value: min(clock.elapsed(at: now) / (Double(minutes) * 60), 1))
                    .tint(isLate ? Theme.absent.text.color : Theme.link.text.color)
                    .accessibilityHidden(true)
            }
            if phases.indices.contains(clock.phase + 1) {
                Text("Ensuite · \(phases[clock.phase + 1].title)").foregroundStyle(Theme.quietText.color)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(card)
    }

    private func controls(_ clock: FieldClock, _ session: ClassSession) -> some View {
        let count = session.phaseDrafts.count
        return HStack(spacing: 8) {
            control("Phase précédente", "backward.end.fill", "previous-phase", clock.phase > 0) {
                change(session) { $0.go(to: $0.phase - 1, at: $1) }
            }
            control(
                clock.isPaused ? "Reprendre" : "Pause", clock.isPaused ? "play.fill" : "pause.fill", "pause-field", true
            ) {
                change(session) { clock, now in
                    if clock.isPaused { clock.resume(at: now) } else { clock.pause(at: now) }
                }
            }
            control("Phase suivante", "forward.end.fill", "next-phase", clock.phase + 1 < count) {
                change(session) { $0.go(to: $0.phase + 1, at: $1) }
            }
        }
    }

    private func control(
        _ title: String, _ image: String, _ id: String, _ isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        return Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: image).font(.title2).accessibilityHidden(true)
                Text(title).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
            }
            .foregroundStyle(isEnabled ? Theme.link.text.color : Theme.quietText.color)
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(isEnabled ? Theme.link.tint.color : Color(uiColor: .tertiarySystemFill), in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityIdentifier(id)
    }

    private func change(_ session: ClassSession, _ work: (inout FieldClock, Date) -> Void) {
        guard var clock = session.clock else { return }
        work(&clock, AppClock.now)
        attempt($saveFailed) { try SenseiStore(context: context).setClock(clock, of: session) }
    }

    // MARK: Around the timer

    private func shortcuts(
        _ session: ClassSession, _ sequence: TeachingSequence, _ owner: SequenceOwner
    ) -> some View {
        // Four on a line, or two on a phone.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
            shortcut("Suivi", "checklist", Theme.present, "field-board") {
                selection.openSession(session.id, of: sequence.id, ownerID: owner.id, today: today)
                dismiss()
            }
            shortcut("Équipes", "person.3", Theme.exempt, "field-teams") { sheet = .teams(session) }
            shortcut("Observations", "square.and.pencil", Theme.link, "field-report") { sheet = .report(session) }
            shortcut("Évaluer", "chart.bar", Theme.forgottenKit, "field-assessment") { sheet = .assessment(sequence) }
        }
    }

    private func shortcut(
        _ title: String, _ image: String, _ colors: Theme.Pair, _ id: String, action: @escaping () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.tileRadius)
        return Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: image).font(.title2).foregroundStyle(colors.text.color).accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 80)
            .background(colors.tint.color, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: End

    private func end() {
        guard let session = allSessions.first(where: { !$0.isGone && $0.id == sessionID }) else { return }
        do {
            try SenseiStore(context: context).setClock(nil, of: session)
            afterDismissal { sheet = .report(session) }
        } catch {
            logFailure("Save", error)
            afterDismissal { saveFailed = true }
        }
    }

    /// After the report of a session that is over, there is nothing left to see here.
    private func closeOnceEnded() {
        let session = allSessions.first { !$0.isGone && $0.id == sessionID }
        if session?.clock == nil { dismiss() }
    }
}

/// Tells on every screen that a session is under way, and opens it again.
struct FieldBar: View {
    let open: (UUID) -> Void

    @Query(filter: #Predicate<ClassSession> { $0.clockStartedAt != nil && !$0.isCancelled }) private var running: [ClassSession]

    init(open: @escaping (UUID) -> Void) { self.open = open }

    var body: some View {
        if let session = running.first(where: { !$0.isGone }), let clock = session.clock {
            Button {
                open(session.id)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: clock.isPaused ? "pause.fill" : "timer").accessibilityHidden(true)
                    Text("Séance en cours · \(session.sequence?.owner?.name ?? "")").fontWeight(.semibold)
                    Spacer(minLength: 0)
                    Text("Reprendre").fontWeight(.semibold)
                }
                .font(.subheadline)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 44)
                .senseiSurface(.control, radius: 22)
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 4)
            .accessibilityIdentifier("field-bar")
        }
    }
}
