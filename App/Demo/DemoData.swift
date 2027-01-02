#if DEBUG
import Foundation
import SenseiCore
import SwiftData

/// Fictitious data for tests and screenshots. Never part of a release build.
enum DemoData {
    enum Mode: Equatable {
        case off
        case reset
        case late
        case years
        case empty
        case long
        case lesson
        case limits
        case planning
        case keep
    }

    /// `-demo` resets the separate test database and fills it, `-demo-empty`
    /// only resets it, `-demo-long` fills it with one large class and a long
    /// sequence, `-demo-late` leaves two sessions to validate instead of one,
    /// `-demo-years` adds a sequence of the year before to "2de 4", `-demo-lesson`
    /// has a lesson today with 30 students, `-demo-limits` a class of one student
    /// and an empty one, `-demo-planning` four classes with their timetable and a
    /// session prepared, `-demo-keep` reopens it. `-demo-keep` wins, so that nothing is erased by mistake.
    static func mode(for arguments: [String]) -> Mode {
        if arguments.contains("-demo-keep") { return .keep }
        if arguments.contains("-demo-empty") { return .empty }
        if arguments.contains("-demo-long") { return .long }
        if arguments.contains("-demo-late") { return .late }
        if arguments.contains("-demo-years") { return .years }
        if arguments.contains("-demo-lesson") { return .lesson }
        if arguments.contains("-demo-limits") { return .limits }
        if arguments.contains("-demo-planning") { return .planning }
        if arguments.contains("-demo") { return .reset }
        return .off
    }

    /// `-demo-today 2026-12-15` makes that day today, with demo data only: the
    /// sessions follow today, and in August they would be in two school years.
    static func daysToDemoDay(
        for arguments: [String], now: Date = .now, timeZone: TimeZone = .current
    ) -> Int {
        guard mode(for: arguments) != .off, let index = arguments.firstIndex(of: "-demo-today"),
            arguments.indices.contains(index + 1)
        else { return 0 }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = arguments[index + 1].split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
            let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return 0 }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: day).day ?? 0
    }

    /// Opens the test database, a file of its own in `directory`. The real one
    /// is never touched.
    @MainActor
    static func container(_ mode: Mode, in directory: URL) throws -> ModelContainer {
        let url = directory.appending(path: "SenseiDemo.store")
        if mode != .keep {
            // SQLite keeps two more files next to the database.
            for suffix in ["", "-shm", "-wal"] {
                let file = directory.appending(path: url.lastPathComponent + suffix)
                if FileManager.default.fileExists(atPath: file.path) {
                    try FileManager.default.removeItem(at: file)
                }
            }
        }
        let container = try SenseiDatabase.container(at: url)
        if mode == .reset {
            try load(into: container.mainContext)
        } else if mode == .late {
            try load(into: container.mainContext, lateCount: 2)
        } else if mode == .years {
            try load(into: container.mainContext)
            try addLastYear(to: container.mainContext)
        } else if mode == .long {
            try loadLong(into: container.mainContext)
        } else if mode == .lesson {
            try loadLesson(into: container.mainContext)
        } else if mode == .limits {
            try loadLimits(into: container.mainContext)
        } else if mode == .planning {
            try loadPlanning(into: container.mainContext)
        }
        return container
    }

    /// Fills an empty database. Dates follow `today`: the current sequence has
    /// three past sessions, the last of which still has to be validated, and
    /// another one comes after it. With a `lateCount` of 2, the second one too.
    @MainActor
    static func load(
        into context: ModelContext, calendar: Calendar = .current, today: Date = AppClock.now, lateCount: Int = 1
    ) throws {
        let store = SenseiStore(context: context, calendar: calendar)
        let schoolYear = defaultSchoolYear(on: today, calendar: calendar)

        let seconde = SchoolClass(name: "2de 4", level: .seconde, track: .gt, schoolYear: schoolYear)
        let terminale = SchoolClass(name: "Tle 6", level: .terminale, track: .gt, schoolYear: schoolYear)
        context.insert(seconde)
        context.insert(terminale)
        let secondes = try store.addStudents((0..<28).map(studentName), to: seconde)
        let terminales = try store.addStudents((28..<36).map(studentName), to: terminale)

        let group = StudentGroup(name: "Groupe badminton", schoolYear: schoolYear)
        context.insert(group)
        group.students = Array(secondes.suffix(6) + terminales.prefix(6))

        // Sessions 15, 8 and 1 days ago, then in 6, 13 and 20 days.
        let start = calendar.date(byAdding: .day, value: -15, to: today) ?? today
        let sequence = try store.createSequence(
            title: "Badminton", activity: "Badminton",
            objective: "Construire le point en déplaçant l'adversaire",
            start: start, sessionCount: 6, owner: .schoolClass(seconde))
        let sessions = (sequence.sessions ?? []).inOrder()

        try store.setMark(AttendanceMark(status: .absent), for: secondes[1], in: sessions[0])
        try store.setMark(AttendanceMark(forgotKit: true), for: secondes[2], in: sessions[0])
        try store.setMark(AttendanceMark(status: .absent), for: secondes[1], in: sessions[1])
        try store.setMark(AttendanceMark(forgotKit: true), for: secondes[6], in: sessions[1])
        try store.validate(sessions[0])
        if lateCount < 2 { try store.validate(sessions[1]) }
        // "Élève D", from the second session to the fourth.
        if let range = DayRange(start: store.date(of: sessions[1]), end: store.date(of: sessions[3])) {
            try store.addExemption(range, to: secondes[3])
        }
        // The next sequence, a week after the last session above.
        let next = calendar.date(byAdding: .day, value: 42, to: start) ?? start
        _ = try store.createSequence(
            title: "", activity: "Volley-ball", objective: "", start: next, sessionCount: 4,
            owner: .schoolClass(seconde))
        try context.save()
    }

    /// "2de 4" as a class kept two years: handball in November of the school year
    /// before. "Élève B" was absent once and forgot their kit once.
    @MainActor
    static func addLastYear(
        to context: ModelContext, calendar: Calendar = .current, today: Date = AppClock.now
    ) throws {
        let store = SenseiStore(context: context, calendar: calendar)
        let gregorian = Calendar(identifier: .gregorian)
        let firstYear = Int(schoolYear(of: today, calendar: calendar).prefix(4)) ?? 0
        guard
            let seconde = try context.fetch(FetchDescriptor<SchoolClass>()).first(where: { $0.name == "2de 4" }),
            let student = (seconde.students ?? []).first(where: { $0.fullName == studentName(1) }),
            let start = gregorian.date(from: DateComponents(year: firstYear - 1, month: 11, day: 9))
        else { return }
        let sequence = try store.createSequence(
            title: "", activity: "Handball", objective: "", start: start, sessionCount: 3,
            owner: .schoolClass(seconde))
        let sessions = (sequence.sessions ?? []).inOrder()
        try store.setMark(AttendanceMark(status: .absent), for: student, in: sessions[0])
        try store.setMark(AttendanceMark(forgotKit: true), for: student, in: sessions[1])
        for session in sessions { try store.validate(session) }
    }

    /// 35 students and 30 weekly sessions, the 20th of them today: the largest
    /// board to expect.
    @MainActor
    static func loadLong(into context: ModelContext, calendar: Calendar = .current, today: Date = AppClock.now) throws
    {
        let store = SenseiStore(context: context, calendar: calendar)
        let schoolClass = SchoolClass(
            name: "1re 2", level: .premiere, track: .gt,
            schoolYear: defaultSchoolYear(on: today, calendar: calendar))
        context.insert(schoolClass)
        let names = (0..<35).map { index in
            index % 6 == 5 ? "\(studentName(index)) Prénom-Composé" : studentName(index)
        }
        let students = try store.addStudents(names, to: schoolClass)
        let start = calendar.date(byAdding: .day, value: -7 * 19, to: today) ?? today
        let sequence = try store.createSequence(
            title: "", activity: "Musculation", objective: "", start: start, sessionCount: 30,
            owner: .schoolClass(schoolClass))
        let past = (sequence.sessions ?? []).inOrder().prefix(19)
        for (week, session) in past.enumerated() {
            for (index, student) in students.enumerated() {
                if (index * 7 + week * 3) % 23 == 0 {
                    try store.toggleAbsence(for: student, in: session)
                } else if (index * 5 + week) % 29 == 0 {
                    try store.toggleKit(for: student, in: session)
                }
            }
            try store.validate(session)
        }
    }

    /// "2de 4" with 30 students, and the third of six sessions of badminton today.
    /// "Élève B" was absent in the two sessions before, both validated.
    @MainActor
    static func loadLesson(
        into context: ModelContext, calendar: Calendar = .current, today: Date = AppClock.now
    ) throws {
        let store = SenseiStore(context: context, calendar: calendar)
        let schoolClass = SchoolClass(
            name: "2de 4", level: .seconde, track: .gt,
            schoolYear: defaultSchoolYear(on: today, calendar: calendar))
        context.insert(schoolClass)
        let students = try store.addStudents((0..<30).map(studentName), to: schoolClass)
        let start = calendar.date(byAdding: .day, value: -14, to: today) ?? today
        let sequence = try store.createSequence(
            title: "Badminton", activity: "Badminton", objective: "", start: start, sessionCount: 6,
            owner: .schoolClass(schoolClass))
        for session in (sequence.sessions ?? []).inOrder().prefix(2) {
            try store.setMark(AttendanceMark(status: .absent), for: students[1], in: session)
            try store.validate(session)
        }
    }

    /// Four classes that follow their slots since two weeks, holidays from the next
    /// Saturday, and volleyball prepared with its equipment. Made for a Tuesday.
    @MainActor
    static func loadPlanning(
        into context: ModelContext, calendar: Calendar = .current, today: Date = AppClock.now
    ) throws {
        let store = SenseiStore(context: context, calendar: calendar)
        let schoolYear = defaultSchoolYear(on: today, calendar: calendar)
        let monday = store.day(today).monday
        try store.startWeeksA(on: monday.adding(days: -14))
        try store.addBreak(named: "Vacances de Noël", days: monday.adding(days: 5)...monday.adding(days: 20))
        let lessons: [(String, SchoolLevel, String, [(Int, WeekCycle, Int, Int, String)])] = [
            ("2de 4", .seconde, "Athlétisme", [(1, .every, 510, 110, "Stade")]),
            ("2de 2", .seconde, "Volley-ball", [(2, .every, 840, 110, "Gymnase A")]),
            ("1re 1", .premiere, "Handball", [(2, .every, 645, 110, "Gymnase B"), (4, .a, 480, 110, "Gymnase A")]),
            ("1re 3", .premiere, "Musculation", [(3, .every, 510, 110, "Salle 2")]),
        ]
        for (index, (name, level, activity, slots)) in lessons.enumerated() {
            let schoolClass = SchoolClass(name: name, level: level, track: .gt, schoolYear: schoolYear)
            context.insert(schoolClass)
            _ = try store.addStudents((index * 6..<index * 6 + 6).map(studentName), to: schoolClass)
            for (weekday, cycle, start, duration, place) in slots {
                guard let time = LessonTime(start: start, duration: duration) else { continue }
                try store.addSlot(
                    WeeklySlot(weekday: weekday, cycle: cycle, time: time, place: place), to: .schoolClass(schoolClass))
            }
            if ProcessInfo.processInfo.arguments.contains("-demo-activity-history") {
                for offset in [-98, -56] {
                    _ = try store.createSequence(
                        title: "", activity: activity, objective: "",
                        start: monday.adding(days: offset).start(in: calendar), sessionCount: 3,
                        owner: .schoolClass(schoolClass))
                }
            }
            let sequence = try store.createSequence(
                title: "", activity: activity, objective: "",
                start: monday.adding(days: -14).start(in: calendar), sessionCount: 6, owner: .schoolClass(schoolClass))
            let sessions = (sequence.sessions ?? []).inOrder()
            for session in sessions where session.day < store.day(today) { try store.validate(session) }
            if activity == "Volley-ball" {
                try prepare(sessions[2], store)
                try assess(sequence, store)
                let link = try store.addLibraryLink(
                    title: "Passe haute", activity: activity, address: "https://example.invalid/passe-haute")
                try store.attachLibraryItem(link, to: .session(sessions[2]))
            }
        }
    }

    /// Two criteria. The start of the sequence is assessed, not its end.
    @MainActor
    private static func assess(_ sequence: TeachingSequence, _ store: SenseiStore) throws {
        var draft = AssessmentFrameworkDraft()
        draft.name = "Volley-ball lycée"
        draft.activity = "Volley-ball"
        draft.criteria = [("Construire l’attaque", 12.0), ("Servir", 8.0)].map { name, points in
            var criterion = AssessmentCriterionDraft(levelCount: 4)
            criterion.name = name
            for index in criterion.levels.indices { criterion.levels[index].points = points * Double(index + 1) / 4 }
            return criterion
        }
        let framework = try store.createFramework(draft)
        try store.setFramework(framework, for: sequence)
        for (index, student) in store.assessmentRows(for: sequence).enumerated() {
            for criterion in framework.orderedAssessmentCriteria {
                try store.setEntry(
                    index == 5 ? .notAssessed : .level(1 + index % 3), for: student, criterion: criterion,
                    sequence: sequence, moment: .diagnostic)
            }
        }
    }

    @MainActor
    private static func prepare(_ session: ClassSession, _ store: SenseiStore) throws {
        let phases = [
            ("Échauffement collectif", 15), ("Passe et manchette", 20), ("Conserver le ballon en 3 × 3", 25),
            ("Matchs en 6 × 6", 40), ("Bilan et rangement", 5),
        ]
        try store.prepare(
            session, objective: "Construire l’attaque en trois touches et appeler le ballon avant la passe.", notes: "",
            phases: phases.map { PhaseDraft(title: $0.0, durationMinutes: $0.1) })
        for (name, owned, needed) in [("Filet et poteaux", 2, 1), ("Ballons de volley", 14, 6), ("Plots", 30, 12), ("Chasubles", 10, 12)] {
            try store.book(needed, of: try store.createItem(named: name, quantity: owned), for: session)
        }
        for booking in session.bookingsByName.prefix(2) { try store.setReady(true, for: booking) }
    }

    static let longName = "Élève Prénom-Composé De La Particule-Interminable"
    static let longTitle = "Construire le point en déplaçant l'adversaire, puis conclure près du filet"

    /// "2de 1" has one student with a long name, in a sequence with a long title.
    /// "2de 0" has a sequence and no student. Both have a session today.
    @MainActor
    static func loadLimits(
        into context: ModelContext, calendar: Calendar = .current, today: Date = AppClock.now
    ) throws {
        let store = SenseiStore(context: context, calendar: calendar)
        let schoolYear = defaultSchoolYear(on: today, calendar: calendar)
        let alone = SchoolClass(name: "2de 1", level: .seconde, track: .gt, schoolYear: schoolYear)
        let empty = SchoolClass(name: "2de 0", level: .seconde, track: .gt, schoolYear: schoolYear)
        context.insert(alone)
        context.insert(empty)
        _ = try store.addStudents([longName], to: alone)
        _ = try store.createSequence(
            title: longTitle, activity: "Badminton", objective: "", start: today, sessionCount: 4,
            owner: .schoolClass(alone))
        _ = try store.createSequence(
            title: "", activity: "Escalade", objective: "", start: today, sessionCount: 4,
            owner: .schoolClass(empty))
    }

    /// "Élève A" to "Élève Z", then "Élève AA", "Élève AB"...
    private static func studentName(_ index: Int) -> String {
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init)
        let name = index < letters.count ? letters[index] : "A" + letters[index - letters.count]
        return "Élève \(name)"
    }
}
#endif
