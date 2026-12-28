import Foundation

/// When the last backup file was written. It belongs to this device and not to
/// the data, so it is kept in the settings of the app, in seconds.
enum LastBackup {
    /// No dot in it: a view would not follow the changes of the value.
    static let key: String = {
        #if DEBUG
        if DemoData.mode(for: ProcessInfo.processInfo.arguments) != .off { return demoKey }
        #endif
        return "lastBackup"
    }()

    /// The date of the last copy read again once written. Another copy, or a
    /// restore, has another date: it is then no longer verified.
    static let verifiedKey = key + "Verified"

    /// Once the file is written: only this counts for the reminder.
    static func record(_ date: Date, in defaults: UserDefaults = .standard, key: String = LastBackup.key) {
        defaults.set(date.timeIntervalSinceReferenceDate, forKey: key)
    }

    static func date(_ seconds: Double?) -> Date? {
        seconds.map { Date(timeIntervalSinceReferenceDate: $0) }
    }

    /// Once a file is restored, the data is that of the file: the last backup is
    /// the day the file was made. Never later than now, as the clock of the other
    /// device may be wrong and the reminder would then stay silent.
    static func seconds(restoring fileDate: Date, now: Date) -> Double {
        min(fileDate, now).timeIntervalSinceReferenceDate
    }

    #if DEBUG
    static let demoKey = "demoLastBackup"

    /// The demo data comes with a backup made today, so that no reminder shows.
    /// `-old-backup` makes it 8 days old and `-no-backup` removes it.
    /// `-demo-keep` leaves it as it was.
    static func prepareDemo(for arguments: [String], in defaults: UserDefaults = .standard, now: Date = .now) {
        switch DemoData.mode(for: arguments) {
        case .off, .keep: return
        case .reset, .empty, .long: break
        }
        if arguments.contains("-no-backup") {
            defaults.removeObject(forKey: demoKey)
        } else {
            let age = arguments.contains("-old-backup") ? 8 : 0
            let date = Calendar.current.date(byAdding: .day, value: -age, to: now) ?? now
            defaults.set(date.timeIntervalSinceReferenceDate, forKey: demoKey)
        }
    }
    #endif
}
