import Foundation
import Observation
import SenseiCore

/// A line of the sidebar.
enum SidebarItem: Hashable {
    case section(AppSection)
    case owner(UUID)
}

/// What a window shows: its section, the class or group, and the sequence and
/// session picked by hand. It is above the screens, which are made again when the
/// window goes from wide to narrow. Everything is kept by id: a restore replaces
/// the objects, not their ids.
@MainActor @Observable final class AppSelection {
    var section: AppSection
    /// The class or group shown. Nil until there is one.
    private(set) var ownerID: UUID?
    /// Like that of the session, this choice holds until the next day.
    private(set) var sequence = DayChoice()
    var session = DayChoice()

    init(section: AppSection = .home) {
        self.section = section
    }

    /// Another class or group forgets what was picked in the one before.
    func selectOwner(_ id: UUID) {
        guard id != ownerID else { return }
        ownerID = id
        forgetChoices()
    }

    /// Keeps the picked session only when the sequence is the one already shown.
    func pickSequence(_ id: UUID, shown: UUID?, today: Date) {
        if id != shown { session = DayChoice() }
        sequence = DayChoice(id, on: today)
    }

    /// Opens the board of a sequence on one of its sessions.
    func openSession(_ id: UUID, of sequenceID: UUID, ownerID: UUID, today: Date) {
        selectOwner(ownerID)
        sequence = DayChoice(sequenceID, on: today)
        session = DayChoice(id, on: today)
        section = .classes
    }

    /// After a restore too: the class stays the same one when it is in the backup.
    func forgetChoices() {
        sequence = DayChoice()
        session = DayChoice()
    }

    /// The line to highlight: the class itself, once one is shown.
    var sidebarItem: SidebarItem? {
        get {
            if section == .classes, let ownerID { return .owner(ownerID) }
            return .section(section)
        }
        set {
            switch newValue {
            case .section(let section)?:
                self.section = section
            case .owner(let id)?:
                selectOwner(id)
                section = .classes
            case nil:
                break
            }
        }
    }
}
