import SenseiCore
import SwiftUI

/// A day as shown on the screens of sequences, such as "mar. 8 déc.".
func dayText(_ date: Date) -> String {
    shortDayText(date, today: AppClock.now, calendar: .current)
}

/// "1 séance", "6 séances".
func sessionCountText(_ count: Int) -> String {
    "\(count) \(count > 1 ? "séances" : "séance")"
}

/// What to tell when the store refuses a change of a sequence of `owner`.
func refusalText(_ error: StoreError, owner: SequenceOwner?) -> String {
    switch error {
    case .overlap(let activity, let end):
        let who = if case .group? = owner { "Ce groupe" } else { "Cette classe" }
        return "\(who) suit déjà « \(activity) » jusqu’au \(fullDayText(end, calendar: .current))"
    case .duplicateDay(let day):
        return "Une séance existe déjà le \(dayText(day))"
    case .slotConflict(let weekday):
        return "Deux créneaux se chevauchent le \(weekdayName(weekday).lowercased()). Change le jour, l’heure ou la semaine de l’un d’eux."
    case .phaseUnderWay:
        return "Le chronomètre est sur la phase que tu supprimes. Termine la séance ou change de phase d’abord."
    case .drawingTooLarge:
        return "Ce dessin est trop lourd. Efface une partie, puis réessaie."
    case .lateSlot(let weekday, let start):
        return "Le créneau du \(weekdayName(weekday).lowercased()) à \(hourText(start)) finirait après minuit : un nouveau cours dure \(newLessonMinutes) minutes. Change l’heure de ce créneau."
    case .tooFewLessons(let found, let asked):
        return "\(found == 0 ? "Aucune date trouvée" : "Seulement \(found) \(found > 1 ? "dates trouvées" : "date trouvée")") sur \(asked) en deux ans. Vérifie les créneaux, la première semaine A et les vacances."
    case .noSessions:
        return "Une séquence garde au moins une séance."
    }
}

/// Runs a change of a sequence. A refusal of the store is put in `refusal`; a
/// failed save raises `failed`. Returns whether the change was made.
@MainActor
func attemptSequenceChange(
    owner: SequenceOwner?, refusal: Binding<String?>, failed: Binding<Bool>,
    _ change: @MainActor () throws -> Void
) -> Bool {
    var message: String?
    let ran = attempt(failed) {
        do {
            try change()
        } catch let error as StoreError {
            message = refusalText(error, owner: owner)
        }
    }
    refusal.wrappedValue = message
    return ran && message == nil
}

extension View {
    /// Tells why a change was refused, while `message` is set. Inside a sheet, it
    /// has to be attached to the content of the sheet.
    func refusalAlert(_ message: Binding<String?>) -> some View {
        alert(
            message.wrappedValue ?? "",
            isPresented: Binding(
                get: { message.wrappedValue != nil },
                set: { if !$0 { message.wrappedValue = nil } })
        ) {
            Button("OK", role: .cancel) {}
        }
    }

    /// Date pickers in French, with weeks starting on Monday.
    func frenchDates() -> some View {
        let locale = Locale(identifier: "fr_FR")
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.firstWeekday = 2
        return environment(\.locale, locale).environment(\.calendar, calendar)
    }
}
