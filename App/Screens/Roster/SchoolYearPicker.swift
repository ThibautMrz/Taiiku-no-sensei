import SenseiCore
import SwiftUI

/// Last, current and next school year, plus the one already chosen if older.
struct SchoolYearPicker: View {
    @Binding var schoolYear: String

    static var current: String {
        year(offset: 0)
    }

    var body: some View {
        Picker("Année scolaire", selection: $schoolYear) {
            ForEach(options, id: \.self) { Text($0) }
        }
    }

    private var options: [String] {
        Set([-1, 0, 1].map { Self.year(offset: $0) } + [schoolYear]).sorted()
    }

    private static func year(offset: Int) -> String {
        let calendar = Calendar(identifier: .gregorian)
        let date = calendar.date(byAdding: .year, value: offset, to: AppClock.now) ?? AppClock.now
        return defaultSchoolYear(on: date, calendar: calendar)
    }
}
