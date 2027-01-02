import SenseiCore
import SwiftUI

/// The start of a lesson, while it is picked, and its end.
struct LessonTimeFields: View {
    @Binding var start: Int
    /// A new lesson always lasts as long. One that exists keeps its own duration.
    var duration = newLessonMinutes

    var body: some View {
        DatePicker("Début", selection: date, displayedComponents: .hourAndMinute)
            .frenchDates()
            .frame(minHeight: 44)
            .accessibilityIdentifier("lesson-start")
        if let time = LessonTime(start: start, duration: duration) {
            LabeledContent("Fin", value: "\(hourText(time.end)) · \(durationText(duration))")
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("lesson-end")
        } else {
            Text("La séance dépasse minuit.").foregroundStyle(Theme.absent.text.color)
        }
    }

    /// A day without any change of hour, in the calendar that the picker shows.
    private var date: Binding<Date> {
        let calendar = Calendar.current
        let day = SchoolDay(number: 2026_01_15)?.start(in: calendar) ?? .distantPast
        return Binding(
            get: { calendar.date(byAdding: .minute, value: start, to: day) ?? day },
            set: {
                let parts = calendar.dateComponents([.hour, .minute], from: $0)
                start = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            })
    }
}

/// The cancel and save buttons of a sheet.
struct SheetButtons: ToolbarContent {
    let save: String
    let isDisabled: Bool
    let id: String
    let cancel: () -> Void
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Annuler", action: cancel)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(save, action: action)
                .disabled(isDisabled)
                .accessibilityIdentifier(id)
        }
    }
}

/// A title of a section, as written.
struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).textCase(nil).foregroundStyle(Theme.quietText.color)
    }
}
