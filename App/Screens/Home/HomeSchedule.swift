import SenseiCore
import SwiftUI

/// A row is an exact interval, not a rounded hour. Even overlapping lessons
/// stay reachable. Old lessons retain their actual length and missing times
/// have a separate row.
struct HomeSchedule: View {
    let days: [HomeSnapshot.Day]
    let breaks: [SchoolBreak]
    let palette: HomePalette
    let next: UUID?
    let selection: AppSelection

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 102
    @State private var width: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Emploi du temps", systemImage: "calendar.day.timeline.left")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize && width >= column * (CGFloat(days.count) + 0.7) {
                table
            } else {
                agenda
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size.width, initial: true) { _, value in width = value }
            }
        }
    }

    private func pause(_ day: HomeSnapshot.Day) -> String? {
        let date = SchoolDay(day.id, calendar: .current)
        guard let item = breaks.first(where: { !$0.isGone && $0.days?.contains(date) == true }) else { return nil }
        return item.name.isEmpty ? "Sans cours" : item.name
    }

    private var table: some View {
        let times = days.flatMap { $0.sessions.map(\.time) }
        let timed = Set(times.compactMap { $0 }).sorted { ($0.start, $0.end) < ($1.start, $1.end) }
        return VStack(spacing: 3) {
            HStack(alignment: .top, spacing: 3) {
                Text("Heures").frame(width: column * 0.6)
                ForEach(days) { day in
                    VStack(spacing: 3) {
                        Text("\(day.weekday) \(day.number)")
                            .foregroundStyle(day.isToday ? palette.accent.text.color : Color.primary)
                        if day.isToday { Text("Aujourd’hui").font(.caption2) }
                        if let name = pause(day) { Text(name).font(.caption2) }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.caption.bold())
            .multilineTextAlignment(.center)
            .padding(.vertical, 8)
            ForEach(timed, id: \.self) { time in row(time) }
            if times.contains(nil) { row(nil) }
        }
        .padding(4)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    private func row(_ time: LessonTime?) -> some View {
        HStack(spacing: 3) {
            Group {
                if let time {
                    Text(clock(time.start) + "\n" + clock(time.end))
                        .monospacedDigit()
                        .accessibilityLabel(lessonTimeText(time))
                } else {
                    Text("À fixer")
                }
            }
            .font(.caption.weight(.semibold))
            .frame(width: column * 0.6)
            ForEach(days) { day in
                VStack(spacing: 3) {
                    ForEach(day.sessions.filter { $0.time == time }) { session in
                        lesson(session, day: day, compact: false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 9))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func clock(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    private var agenda: some View {
        let pivot = days.firstIndex { $0.isToday } ?? days.startIndex
        return ForEach(Array(days[pivot...]) + Array(days[..<pivot])) { day in
            if !day.sessions.isEmpty || pause(day) != nil {
                Text(day.title).font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
                if let name = pause(day) { Text(name).font(.subheadline) }
                ForEach(day.sessions) { session in
                    lesson(session, day: day, compact: true)
                }
            }
        }
    }

    private func lesson(_ session: HomeSnapshot.Session, day: HomeSnapshot.Day, compact: Bool) -> some View {
        let upcoming = session.id == next
        return Button {
            selection.homeLessonID = session.id
        } label: {
            VStack(alignment: compact ? .leading : .center, spacing: 3) {
                if upcoming {
                    Text("Prochain cours").font(.caption.bold())
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .foregroundStyle(Color.primary)
                        .background(Color(uiColor: .systemBackground), in: Capsule())
                }
                if compact {
                    Text(session.time.map { lessonTimeText($0) } ?? "Horaire à fixer")
                        .font(.subheadline.weight(.semibold))
                }
                Text(session.ownerName).fontWeight(.bold)
                Text(session.activity)
                if !session.venue.isEmpty { Text(session.venue) }
                if session.isCancelled { Text("Annulée").bold() }
            }
            .font(compact ? .body : .caption)
            .foregroundStyle(Color.primary)
            .multilineTextAlignment(compact ? .leading : .center)
            .padding(compact ? 12 : 6)
            .frame(maxWidth: .infinity, minHeight: 52, maxHeight: .infinity, alignment: compact ? .leading : .center)
            .background(palette.shade(session.colorSlot), in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                if upcoming { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.accent.text.color, lineWidth: 2) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(HomePress())
        .accessibilityLabel([
            upcoming ? "Prochain cours" : nil, day.title, session.time.map { lessonTimeText($0) } ?? "Horaire à fixer",
            session.ownerName, session.place, session.venue, session.isCancelled ? "annulée" : nil,
            pause(day),
        ].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Ouvrir la préparation de la séance")
        .accessibilityIdentifier("home-grid-\(session.ownerName)-\(session.number)")
    }
}

struct HomePress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed && !reduced ? 0.97 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
