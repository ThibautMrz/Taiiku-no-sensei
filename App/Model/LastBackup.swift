import Foundation
import SenseiCore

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

    /// The date of the last copy read again once written. Another copy has another
    /// date: it is then no longer verified.
    static let verifiedKey = verifiedKey(for: key)
    /// The date of the copy the data comes from, until another one is written.
    static let restoredKey = restoredKey(for: key)

    static func verifiedKey(for key: String) -> String { key + "Verified" }
    static func restoredKey(for key: String) -> String { key + "Restored" }

    /// Once the file is written.
    static func recordCopy(of date: Date, in defaults: UserDefaults = .standard, key: String = LastBackup.key) {
        defaults.set(date.timeIntervalSinceReferenceDate, forKey: key)
        defaults.removeObject(forKey: restoredKey(for: key))
    }

    /// Once the written file was read again.
    static func recordCheck(of date: Date, in defaults: UserDefaults = .standard, key: String = LastBackup.key) {
        defaults.set(date.timeIntervalSinceReferenceDate, forKey: verifiedKey(for: key))
    }

    /// The data is that of the file, and so is the date of the last backup.
    static func recordRestore(
        of fileDate: Date, now: Date, in defaults: UserDefaults = .standard, key: String = LastBackup.key
    ) {
        let date = seconds(restoring: fileDate, now: now)
        defaults.set(date, forKey: restoredKey(for: key))
        defaults.set(date, forKey: key)
    }

    /// What is known of the copy made at `last`, from the three dates kept.
    static func state(last: Double, verified: Double?, restored: Double?) -> LastCopy {
        if restored == last { return .restored }
        return verified == last ? .verified : .unverified
    }

    /// The line about the last copy, from the three dates kept.
    static func text(last: Double?, verified: Double?, restored: Double?, calendar: Calendar) -> String {
        guard let last, let day = date(last) else { return noBackupText }
        let copy = state(last: last, verified: verified, restored: restored)
        return backupCopyText(day, copy, calendar: calendar)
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
    static func prepareDemo(for arguments: [String], in defaults: UserDefaults = .standard, now: Date = AppClock.now) {
        switch DemoData.mode(for: arguments) {
        case .off, .keep: return
        case .reset, .late, .years, .empty, .long, .lesson, .limits, .planning: break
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
