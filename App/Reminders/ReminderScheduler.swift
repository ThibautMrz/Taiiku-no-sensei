import Foundation
import Observation
import SenseiCore
import SwiftData
import UserNotifications

/// What the app asks of the notifications of the device. Tests give another one.
@MainActor protocol ReminderCenter {
    /// Asks once, then gives the answer kept by the device.
    func authorize() async -> Bool
    func isAuthorized() async -> Bool
    /// The reminders that wait become these. Those already shown stay only when they are in `valid`.
    func replace(with reminders: [Reminder], valid: Set<String>) async
}

/// Keeps the reminders of the device in step with the data. They belong to the device:
/// they are in its settings, and not in the backup.
@MainActor @Observable final class ReminderScheduler {
    /// The system keeps 64 of them, and forgets the others.
    static let limit = 60

    private(set) var kinds: Set<Reminder.Kind>
    /// The teacher refused the notifications, in the settings of the device.
    private(set) var isRefused = false
    /// The reminder that was tapped, until the window opens it.
    var opened: Reminder.Target?

    private let center: any ReminderCenter
    private let defaults: UserDefaults
    private let calendar: Calendar
    private var lastUpdate: Task<Void, Never>?

    init(center: any ReminderCenter, defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.center = center
        self.defaults = defaults
        self.calendar = calendar
        kinds = Set(Reminder.Kind.allCases.filter { defaults.bool(forKey: Self.key($0)) })
    }

    private static func key(_ kind: Reminder.Kind) -> String { "reminder-\(kind.rawValue)" }

    /// Turning one on asks for the permission first. Refused, it stays off.
    func set(_ kind: Reminder.Kind, isOn: Bool, context: ModelContext) async {
        if isOn {
            isRefused = await !center.authorize()
            guard !isRefused else { return }
            kinds.insert(kind)
        } else {
            kinds.remove(kind)
        }
        defaults.set(isOn, forKey: Self.key(kind))
        await update(from: context)
    }

    /// The permission can change in the settings of the device.
    func checkPermission() async {
        guard !kinds.isEmpty else {
            isRefused = false
            return
        }
        isRefused = await !center.isAuthorized()
    }

    /// Reads the sessions, then replaces every reminder. One update at a time, in order.
    func update(from context: ModelContext, now: Date = AppClock.now) async {
        let found = Result { try self.reminders(in: context, now: now) }
        guard case .success(let (coming, valid)) = found else {
            if case .failure(let error) = found { logFailure("Reminders", error) }
            return
        }
        let (previous, center) = (lastUpdate, center)
        let update = Task {
            await previous?.value
            await center.replace(with: coming, valid: valid)
        }
        lastUpdate = update
        await update.value
    }

    /// Those to come, and the ids of all that are still true, as one can be on the screen already.
    func reminders(in context: ModelContext, now: Date) throws -> (coming: [Reminder], valid: Set<String>) {
        guard !kinds.isEmpty else { return ([], []) }
        let store = SenseiStore(context: context, calendar: calendar)
        let today = store.day(now)
        let (first, last) = (today.adding(days: -31).number, today.adding(days: 120).number)
        let sessions = try context.fetch(
            FetchDescriptor(
                predicate: #Predicate<ClassSession> {
                    $0.dayNumber >= first && $0.dayNumber <= last && !$0.isCancelled
                }))
        let lessons = sessions.compactMap { session -> ReminderLesson? in
            guard let sequence = session.sequence, let owner = sequence.owner, !owner.isArchived else { return nil }
            return ReminderLesson(
                id: session.id, day: session.day, time: session.time, title: "\(owner.name) · \(sequence.activity)",
                gaps: session.preparationGaps,
                needsValidation: !session.isValidated && owner.students.contains { !$0.isArchived },
                isCancelled: false)
        }
        let breaks = try context.fetch(FetchDescriptor<SchoolBreak>()).compactMap(\.days)
        let all = SenseiCore.reminders(for: lessons, kinds: kinds, breaks: breaks)
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return (Array(all.filter { $0.isAfter(today, minute: minute) }.prefix(Self.limit)), Set(all.map(\.id)))
    }
}

extension Reminder {
    /// What a tap on it opens.
    struct Target: Equatable, Sendable {
        let kind: Kind
        let sessionID: UUID
    }
}

extension ClassSession {
    var preparationGaps: [PreparationGap] {
        SenseiCore.preparationGaps(
            objective: objective, phaseCount: (phases ?? []).count { !$0.isGone }, time: time, place: place)
    }
}

/// The notifications of the device. They are local: nothing leaves it.
@MainActor final class DeviceReminderCenter: NSObject, ReminderCenter, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private let onOpen: @MainActor (Reminder.Target) -> Void

    init(onOpen: @escaping @MainActor (Reminder.Target) -> Void) {
        self.onOpen = onOpen
        super.init()
        center.delegate = self
    }

    func authorize() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func isAuthorized() async -> Bool {
        [.authorized, .provisional, .ephemeral].contains(await center.notificationSettings().authorizationStatus)
    }

    func replace(with reminders: [Reminder], valid: Set<String>) async {
        // The app has no other notification.
        center.removeAllPendingNotificationRequests()
        let old = await center.deliveredNotifications().map(\.request.identifier).filter { !valid.contains($0) }
        center.removeDeliveredNotifications(withIdentifiers: old)
        for reminder in reminders {
            do { try await center.add(reminder.request) } catch {
                logFailure("Reminder", error)
                return
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner, .list] }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard let target = Reminder.Target(identifier: response.notification.request.identifier) else { return }
        await onOpen(target)
    }
}

extension Reminder.Target {
    /// From the `id` of a reminder.
    init?(identifier: String) {
        let parts = identifier.split(separator: " ")
        guard parts.count == 4, let kind = Reminder.Kind(rawValue: String(parts[0])),
            let id = UUID(uuidString: String(parts[1]))
        else { return nil }
        self.init(kind: kind, sessionID: id)
    }
}

extension Reminder {
    /// Without a time zone: 18 h stays 18 h wherever the device goes.
    var dateComponents: DateComponents {
        DateComponents(
            year: day.number / 10_000, month: day.number / 100 % 100, day: day.number % 100, hour: minute / 60,
            minute: minute % 60)
    }

    fileprivate var request: UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        return UNNotificationRequest(
            identifier: id, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false))
    }
}

#if DEBUG
/// For the demo data: it accepts everything and shows nothing. `-refuse-reminders` refuses.
struct DemoReminderCenter: ReminderCenter {
    private var accepts: Bool { !ProcessInfo.processInfo.arguments.contains("-refuse-reminders") }

    func authorize() async -> Bool { accepts }
    func isAuthorized() async -> Bool { accepts }
    func replace(with reminders: [Reminder], valid: Set<String>) async {}
}
#endif
