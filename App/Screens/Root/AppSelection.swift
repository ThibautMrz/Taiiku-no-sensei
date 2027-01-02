import Foundation
import Observation
import SenseiCore

/// A line of the sidebar.
enum SidebarItem: Hashable {
    case section(AppSection)
    case owner(UUID)
}

/// A page above the tabs of the section "Classes".
enum ClassesPage: Hashable {
    case list
}

/// How the timetable is shown.
enum PlanningMode: CaseIterable {
    case week
    case month
    case list
}

/// The session on the field, by id.
struct FieldSession: Identifiable, Hashable {
    let id: UUID
}

/// What a window shows: its section, the class or group, and the sequence and
/// session picked by hand. It is above the screens, which are made again when the
/// window goes from wide to narrow. Everything is kept by id: a restore replaces
/// the objects, not their ids.
@MainActor @Observable final class AppSelection {
    /// Leaving the classes closes their list: they always open on the last class.
    var section: AppSection {
        get { shownSection }
        set {
            shownSection = newValue
            if newValue != .classes { classesPath = [] }
        }
    }
    private var shownSection: AppSection
    /// Holds the list of the classes while it is open.
    var classesPath: [ClassesPage] = []

    var showsClassList: Bool { section == .classes && !classesPath.isEmpty }
    /// The class or group shown. Nil until there is one.
    private(set) var ownerID: UUID?
    /// Like that of the session, this choice holds until the next day.
    private(set) var sequence = DayChoice()
    var session = DayChoice()
    /// The student of the inspector.
    var student = DayChoice()
    /// On a narrow screen: all the sessions side by side, instead of the list of
    /// one day.
    var showsTable = false
    var planningMode = PlanningMode.week
    /// The day of the timetable. It holds until the next day, as the other choices.
    private var planningChoice: (day: SchoolDay, madeOn: SchoolDay)?
    /// The session whose preparation is open.
    var plannedSessionID: UUID?

    // Window state: independent from the planning destination and the selected board.
    var homeLessonID: UUID?
    var activityLessonID: UUID?
    var activityFilter = SequenceListSnapshot.State.current
    var foldedActivityOwners: Set<UUID> = []
    /// The session shown full screen on the field. Closing it leaves its timer going.
    var fieldSession: FieldSession?
    private var home = HomeChoice()

    /// What was picked at home, for the day of the choice only.
    private struct HomeChoice {
        var madeOn = Date.distantPast
        /// A day of the week. Nil is today.
        var day: Date?
        var showsAllLate = false
    }

    init(section: AppSection = .home) {
        shownSection = section
    }

    /// The list of all the classes and groups, above the board of the last one.
    func showClassList() {
        section = .classes
        classesPath = [.list]
    }

    /// Opens the board of a class or group, from anywhere.
    func openOwner(_ id: UUID) {
        selectOwner(id)
        section = .classes
        classesPath = []
    }

    /// Another class or group forgets what was picked in the one before.
    func selectOwner(_ id: UUID) {
        guard id != ownerID else { return }
        ownerID = id
        forgetBoardChoices()
    }

    /// Keeps the picked session only when the sequence is the one already shown.
    func pickSequence(_ id: UUID, shown: UUID?, today: Date) {
        if id != shown {
            session = DayChoice()
            student = DayChoice()
        }
        sequence = DayChoice(id, on: today)
    }

    /// Opens the board of a sequence on one of its sessions.
    func openSession(_ id: UUID, of sequenceID: UUID, ownerID: UUID, today: Date) {
        selectOwner(ownerID)
        sequence = DayChoice(sequenceID, on: today)
        session = DayChoice(id, on: today)
        student = DayChoice()
        showsTable = false
        section = .classes
        classesPath = []
    }

    /// After a restore too: the class stays the same one when it is in the backup.
    func forgetChoices() {
        forgetBoardChoices()
        home = HomeChoice()
        planningChoice = nil
        plannedSessionID = nil
        homeLessonID = nil
        activityLessonID = nil
        activityFilter = .current
        foldedActivityOwners.removeAll()
        fieldSession = nil
    }

    // MARK: Timetable

    func planningDay(on today: SchoolDay) -> SchoolDay {
        planningChoice.flatMap { $0.madeOn == today ? $0.day : nil } ?? today
    }

    /// Opens the preparation of a session, from anywhere.
    func openPlan(_ id: UUID, day: SchoolDay, today: SchoolDay) {
        pickPlanningDay(day, today: today)
        plannedSessionID = id
        section = .planning
    }

    func pickPlanningDay(_ day: SchoolDay, today: SchoolDay) {
        planningChoice = (day, today)
    }

    private func forgetBoardChoices() {
        sequence = DayChoice()
        session = DayChoice()
        student = DayChoice()
    }

    // MARK: Home

    func homeDay(on today: Date, calendar: Calendar) -> Date? {
        homeChoice(on: today, calendar: calendar).day
    }

    func showsAllLate(on today: Date, calendar: Calendar) -> Bool {
        homeChoice(on: today, calendar: calendar).showsAllLate
    }

    func pickHomeDay(_ day: Date, today: Date, calendar: Calendar = .current) {
        var choice = homeChoice(on: today, calendar: calendar)
        choice.day = day
        choice.madeOn = today
        home = choice
    }

    func showAllLate(today: Date, calendar: Calendar = .current) {
        var choice = homeChoice(on: today, calendar: calendar)
        choice.showsAllLate = true
        choice.madeOn = today
        home = choice
    }

    /// Empty when `today` is another day than that of the choice.
    private func homeChoice(on today: Date, calendar: Calendar) -> HomeChoice {
        calendar.isDate(home.madeOn, inSameDayAs: today) ? home : HomeChoice()
    }

    // MARK: Sidebar

    /// The line to highlight: the class itself, once one is shown.
    var sidebarItem: SidebarItem? {
        get {
            if section == .classes, !showsClassList, let ownerID { return .owner(ownerID) }
            return .section(section)
        }
        set {
            // The list of the sidebar can write back the line it was just given.
            if let newValue, newValue != sidebarItem { choose(newValue) }
        }
    }

    /// After a tap on a line, even on the one already selected.
    func choose(_ item: SidebarItem) {
        switch item {
        case .section(let section):
            self.section = section
            classesPath = []
        case .owner(let id):
            openOwner(id)
        }
    }
}
