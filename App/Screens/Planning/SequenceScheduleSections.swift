import SenseiCore
import SwiftData
import SwiftUI

/// The hours and the place that a new sequence has once for all its sessions.
struct SequenceScheduleDraft: Equatable {
    /// Counts only for a class that has slots.
    var followsSlots = true
    var start = 480
    var place = ""
    var cycle = WeekCycle.every

    /// For a sequence that starts on `day`. Nil when a lesson would go past midnight.
    @MainActor
    func schedule(from day: SchoolDay, for owner: SequenceOwner) -> LessonSchedule? {
        if followsSlots && owner.hasSlots { return .slots }
        return LessonTime.newLesson(at: start).map {
            .weekly(WeeklySlot(weekday: day.weekday, cycle: cycle, time: $0, place: place))
        }
    }
}

extension SequenceOwner {
    fileprivate var hasSlots: Bool { timeSlots.contains { !$0.isGone && $0.slot != nil } }
}

/// The common hours and place of a new sequence, then each of its dates: those kept,
/// with what falls at the same time, and those that the holidays take.
struct SequenceScheduleSections: View {
    let owner: SequenceOwner
    let start: SchoolDay
    let count: Int
    @Binding var draft: SequenceScheduleDraft

    @Environment(\.modelContext) private var context

    private struct Row: Identifiable {
        /// Nil for a date left out.
        let number: Int?
        let day: SchoolDay
        let detail: String
        var warnings: [String] = []
        var id: String { number.map { "session-\($0)" } ?? "skipped-\(day.number)" }
    }

    var body: some View {
        let store = SenseiStore(context: context)
        let letter = (try? store.weekLetters())?.letter(of: start)
        Section {
            if owner.hasSlots {
                Toggle("Suivre les créneaux de la classe", isOn: $draft.followsSlots)
                    .accessibilityIdentifier("follow-slots")
            }
            if !(owner.hasSlots && draft.followsSlots) {
                LessonTimeFields(start: $draft.start)
                TextField("Lieu (facultatif)", text: $draft.place)
                    .submitLabel(.done)
                    .accessibilityIdentifier("sequence-place")
                if let letter {
                    Picker("Semaines", selection: $draft.cycle) {
                        Text("Toutes").tag(WeekCycle.every)
                        // The first lesson is on the day picked.
                        Text(weekLetterText(letter) ?? "").tag(letter)
                    }
                    .accessibilityIdentifier("sequence-cycle")
                }
            }
        } header: {
            SectionTitle("Horaire et lieu communs")
        }
        // A start in another week changes the letter to propose.
        .onChange(of: letter) { if draft.cycle != .every { draft.cycle = letter ?? .every } }
        dates(store)
    }

    @ViewBuilder
    private func dates(_ store: SenseiStore) -> some View {
        let (rows, refusal) = preview(store)
        let skipped = rows.count { $0.number == nil }
        Section {
            ForEach(rows) { row in line(row) }
            if let refusal {
                Label(refusal, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.forgottenKit.text.color)
                    .accessibilityIdentifier("schedule-refusal")
            }
        } header: {
            SectionTitle("Dates des séances")
        } footer: {
            if skipped > 0 {
                Text(
                    skipped == 1
                        ? "1 date est écartée : ce jour est sans cours."
                        : "\(skipped) dates sont écartées : ces jours sont sans cours."
                )
                .foregroundStyle(Theme.quietText.color)
                .accessibilityIdentifier("skipped-count")
            }
        }
    }

    private func line(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(row.number.map { "Séance \($0)" } ?? "Pas de cours")
                Spacer()
                VStack(alignment: .trailing) {
                    Text(dayText(row.day.start(in: .current)))
                        .strikethrough(row.number == nil)
                        .accessibilityIdentifier(row.number.map { "preview-date-\($0)" } ?? "skipped-date")
                    if !row.detail.isEmpty { Text(row.detail).font(.footnote) }
                }
                .foregroundStyle(Theme.quietText.color)
            }
            ForEach(row.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.forgottenKit.text.color)
            }
        }
        .foregroundStyle(row.number == nil ? Theme.quietText.color : Color.primary)
    }

    /// The dates that the save creates, and those it leaves out, in order. Then why the
    /// save would be refused.
    private func preview(_ store: SenseiStore) -> (rows: [Row], refusal: String?) {
        guard let schedule = draft.schedule(from: start, for: owner) else { return ([], nil) }
        let plan: SequencePlan
        do {
            plan = try store.plan(from: start, count: count, following: schedule, for: owner)
        } catch {
            return ([], (error as? StoreError).map { refusalText($0, owner: owner) })
        }
        let found = plan.lessons.count
        let refusal = found < count ? refusalText(.tooFewLessons(found: found, asked: count), owner: owner) : nil
        let warnings = (try? store.warnings(for: plan.lessons, of: owner)) ?? []
        let kept = plan.lessons.enumerated().map { index, lesson in
            Row(
                number: index + 1, day: lesson.day, detail: lessonTimeText(lesson.time),
                warnings: warnings.indices.contains(index) ? warnings[index] : [])
        }
        let skipped = plan.skipped.map { Row(number: nil, day: $0.day, detail: $0.name) }
        return ((kept + skipped).sorted { ($0.day, $0.number ?? 0) < ($1.day, $1.number ?? 0) }, refusal)
    }
}
