import Foundation
import Observation
import SenseiCore
import SwiftData
import UserNotifications

/// A reminder as the device holds it.
struct HeldReminder: Equatable, Sendable {
    let id: String
    let title: String
    let body: String

    func isSame(as reminder: Reminder) -> Bool {
        id == reminder.id && title == reminder.title && body == reminder.body
    }
}

/// What the app asks of the notifications of the device. Tests give another one.
@MainActor protocol ReminderCenter {
    /// Asks once, then gives the answer kept by the device.
    func authorize() async -> Bool
    func isAuthorized() async -> Bool
    func waiting() async -> [HeldReminder]
    /// Those on the screen of the device.
    func shown() async -> [HeldReminder]
    /// Takes the place of the one with the same id. `isShown` corrects one that is already
    /// on the screen, without any sound, instead of waiting for its moment.
    func add(_ reminder: Reminder, isShown: Bool) async throws
    func remove(waiting ids: [String])
    func remove(shown ids: [String])
}

extension ReminderCenter {
    /// Changes only what has to. What is no longer true goes, and one that the device
    /// refuses prevents none of the others: it is tried again at the next update.
    func reconcile(coming: [Reminder], valid: [Reminder]) async {
        func add(_ reminder: Reminder, isShown: Bool) async -> Bool {
            do {
                try await self.add(reminder, isShown: isShown)
                return true
            } catch {
                logFailure("Reminder", error)
                return false
            }
        }
        let waiting = await waiting()
        let ids = Set(coming.map(\.id))
        remove(waiting: waiting.map(\.id).filter { !ids.contains($0) })
        for reminder in coming where !waiting.contains(where: { $0.isSame(as: reminder) }) {
            // The old words would be wrong.
            if await !add(reminder, isShown: false) { remove(waiting: [reminder.id]) }
        }
        for held in await shown() {
            guard let reminder = valid.first(where: { $0.id == held.id }) else {
                remove(shown: [held.id])
                continue
            }
            if held.isSame(as: reminder) { continue }
            if await !add(reminder, isShown: true) { remove(shown: [held.id]) }
        }
    }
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

    /// Reads the sessions, then corrects the reminders. One update at a time, in order.
    func update(from context: ModelContext, now: Date = AppClock.now) async {
        let found = Result { try self.reminders(in: context, now: now) }
        guard case .success(let (coming, valid)) = found else {
            if case .failure(let error) = found { logFailure("Reminders", error) }
            return
        }
        let (previous, center) = (lastUpdate, center)
        let update = Task {
            await previous?.value
            await center.reconcile(coming: coming, valid: valid)
        }
        lastUpdate = update
        await update.value
    }

    /// Those to come, and all that are still true, as one can be on the screen already.
    func reminders(in context: ModelContext, now: Date) throws -> (coming: [Reminder], valid: [Reminder]) {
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
        return (Array(all.filter { $0.isAfter(today, minute: minute) }.prefix(Self.limit)), all)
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

    // The app has no other notification than its reminders.

    func waiting() async -> [HeldReminder] {
        await center.pendingNotificationRequests().map(HeldReminder.init)
    }

    func shown() async -> [HeldReminder] {
        await center.deliveredNotifications().map { HeldReminder($0.request) }
    }

    func add(_ reminder: Reminder, isShown: Bool) async throws {
        try await center.add(reminder.request(isShown: isShown))
    }

    func remove(waiting ids: [String]) {
        if !ids.isEmpty { center.removePendingNotificationRequests(withIdentifiers: ids) }
    }

    func remove(shown ids: [String]) {
        if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // A correction of one already seen only changes its words.
        notification.request.content.interruptionLevel == .passive ? .list : [.banner, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard let target = Reminder.Target(identifier: response.notification.request.identifier) else { return }
        await onOpen(target)
    }
}

extension HeldReminder {
    fileprivate init(_ request: UNNotificationRequest) {
        self.init(id: request.identifier, title: request.content.title, body: request.content.body)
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

    fileprivate func request(isShown: Bool) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if isShown { content.interruptionLevel = .passive } else { content.sound = .default }
        return UNNotificationRequest(
            identifier: id, content: content,
            trigger: isShown ? nil : UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false))
    }
}

#if DEBUG
/// For the demo data: it accepts everything and shows nothing. `-refuse-reminders` refuses.
struct DemoReminderCenter: ReminderCenter {
    private var accepts: Bool { !ProcessInfo.processInfo.arguments.contains("-refuse-reminders") }

    func authorize() async -> Bool { accepts }
    func isAuthorized() async -> Bool { accepts }
    func waiting() async -> [HeldReminder] { [] }
    func shown() async -> [HeldReminder] { [] }
    func add(_ reminder: Reminder, isShown: Bool) async throws {}
    func remove(waiting ids: [String]) {}
    func remove(shown ids: [String]) {}
}
#endif
