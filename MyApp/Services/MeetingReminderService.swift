import Foundation
import EventKit
import Observation
import UserNotifications
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// A calendar event that will get a reminder notification.
struct UpcomingMeeting: Identifiable, Hashable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let calendarTitle: String
    let calendarColor: Color
    let location: String?
    let joinURL: URL?
}

/// Reads the person's calendars and schedules a notification a few minutes before every meeting.
///
/// Notifications are scheduled with the system, so they arrive even when the app isn't running.
/// The app re-syncs whenever the calendar changes and every 15 minutes while it's open
/// (on the Mac it keeps running in the menu bar), so newly added meetings are picked up too.
@MainActor
@Observable
final class MeetingReminderService {
    static let shared = MeetingReminderService()

    static let categoryIdentifier = "globemeet.meeting"
    static let joinActionIdentifier = "globemeet.join"
    static let joinURLKey = "joinURL"
    private static let requestPrefix = "globemeet.meeting."

    /// The system allows 64 pending notifications per app; keep a little headroom.
    private static let maxScheduled = 60
    private static let lookAheadDays = 7

    // MARK: Settings

    var isEnabled: Bool = UserDefaults.standard.bool(forKey: "globeMeet.reminders.enabled") {
        didSet { UserDefaults.standard.set(isEnabled, forKey: "globeMeet.reminders.enabled") }
    }

    /// Minutes before the meeting starts that the notification fires. Defaults to 10.
    var leadMinutes: Int = (UserDefaults.standard.object(forKey: "globeMeet.reminders.lead") as? Int) ?? 10 {
        didSet {
            UserDefaults.standard.set(leadMinutes, forKey: "globeMeet.reminders.lead")
            Task { await sync() }
        }
    }

    // MARK: State

    private(set) var upcoming: [UpcomingMeeting] = []
    private(set) var scheduledCount = 0
    private(set) var lastSync: Date?
    private(set) var calendarStatus = EKEventStore.authorizationStatus(for: .event)
    private(set) var notificationStatus: UNAuthorizationStatus = .notDetermined
    private(set) var problem: String?
    /// Updated at the start of every minute so countdowns (like the menu bar bell) stay current.
    private(set) var currentMinute = Date.now

    private let store = CalendarService.store
    private let center = UNUserNotificationCenter.current()
    private var monitorTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?

    var hasCalendarAccess: Bool { calendarStatus == .fullAccess }
    var hasNotificationAccess: Bool {
        notificationStatus == .authorized || notificationStatus == .provisional
    }
    var isWorking: Bool { isEnabled && hasCalendarAccess && hasNotificationAccess }

    /// The next meeting that hasn't started yet.
    var nextMeeting: UpcomingMeeting? {
        upcoming.first { $0.start > currentMinute }
    }

    private init() {
        registerCategories()
        startClock()
    }

    /// Ticks `currentMinute` on each minute boundary. The service lives as long as the app.
    private func startClock() {
        clockTask = Task {
            while !Task.isCancelled {
                let seconds = 60 - Calendar.current.component(.second, from: .now)
                try? await Task.sleep(for: .seconds(seconds))
                currentMinute = .now
            }
        }
    }

    // MARK: Turning reminders on and off

    /// Called at launch: resumes syncing if reminders were turned on before.
    func start() async {
        await refreshPermissionStatus()
        guard isEnabled else { return }
        await sync()
        startMonitoring()
    }

    /// Asks for calendar and notification permission, then schedules reminders.
    func enable() async {
        problem = nil
        do {
            if calendarStatus != .fullAccess {
                _ = try await store.requestFullAccessToEvents()
            }
            if notificationStatus == .notDetermined {
                _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            }
        } catch {
            problem = error.localizedDescription
        }
        await refreshPermissionStatus()
        isEnabled = true
        await sync()
        startMonitoring()
    }

    func disable() {
        isEnabled = false
        monitorTask?.cancel()
        monitorTask = nil
        Task { await removeScheduledReminders() }
        upcoming = []
        scheduledCount = 0
    }

    func refreshPermissionStatus() async {
        calendarStatus = EKEventStore.authorizationStatus(for: .event)
        notificationStatus = await center.notificationSettings().authorizationStatus
    }

    // MARK: Syncing

    /// Re-reads the calendar and replaces all scheduled meeting reminders.
    func sync() async {
        await refreshPermissionStatus()
        guard isEnabled else { return }
        guard hasCalendarAccess else {
            problem = "Globe Meet needs full calendar access to see your meetings."
            return
        }
        guard hasNotificationAccess else {
            problem = "Notifications are turned off for Globe Meet."
            return
        }
        problem = nil

        let meetings = fetchUpcomingMeetings()
        upcoming = meetings
        await removeScheduledReminders()

        var scheduled = 0
        for meeting in meetings where scheduled < Self.maxScheduled {
            guard let request = makeRequest(for: meeting) else { continue }
            do {
                try await center.add(request)
                scheduled += 1
            } catch {
                problem = "Couldn’t schedule a reminder: \(error.localizedDescription)"
            }
        }
        scheduledCount = scheduled
        lastSync = .now
    }

    /// Re-syncs when the calendar changes, and every 15 minutes as a safety net.
    private func startMonitoring() {
        guard monitorTask == nil else { return }
        // The service is a shared singleton that lives as long as the app, so capturing it is fine.
        monitorTask = Task {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { @MainActor in
                    for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged) {
                        await self.sync()
                    }
                }
                group.addTask { @MainActor in
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(15 * 60))
                        await self.sync()
                    }
                }
            }
        }
    }

    private func fetchUpcomingMeetings() -> [UpcomingMeeting] {
        let now = Date.now
        guard let end = Calendar.current.date(byAdding: .day, value: Self.lookAheadDays, to: now) else { return [] }
        let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-3600), end: end, calendars: nil)

        return store.events(matching: predicate)
            .filter { event in
                // Only timed meetings that haven't started, weren't cancelled, and weren't declined.
                guard !event.isAllDay, event.status != .canceled, event.startDate > now else { return false }
                let myStatus = event.attendees?.first(where: \.isCurrentUser)?.participantStatus
                return myStatus != .declined
            }
            .sorted { $0.startDate < $1.startDate }
            .map { event in
                UpcomingMeeting(
                    id: "\(event.calendarItemIdentifier)-\(Int(event.startDate.timeIntervalSince1970))",
                    title: (event.title?.isEmpty == false ? event.title : nil) ?? "Untitled meeting",
                    start: event.startDate,
                    end: event.endDate,
                    calendarTitle: event.calendar?.title ?? "",
                    calendarColor: event.calendar.map { Color(cgColor: $0.cgColor) } ?? .orange,
                    location: event.location?.isEmpty == false ? event.location : nil,
                    joinURL: Self.joinURL(for: event)
                )
            }
    }

    private func makeRequest(for meeting: UpcomingMeeting) -> UNNotificationRequest? {
        let fireDate = meeting.start.addingTimeInterval(TimeInterval(-leadMinutes * 60))
        // If we're already inside the reminder window (e.g. the meeting was just added), notify right away.
        let delay = max(fireDate.timeIntervalSinceNow, 1)
        guard meeting.start.timeIntervalSinceNow > 0 else { return nil }

        let content = UNMutableNotificationContent()
        let minutesLeft = Int((meeting.start.timeIntervalSinceNow - delay) / 60.0 + 0.5)
        content.title = minutesLeft >= leadMinutes ? "Meeting in \(leadMinutes) minutes" : "Meeting starting soon"
        content.subtitle = meeting.title
        var body = "Starts at \(meeting.start.formatted(date: .omitted, time: .shortened))"
        if let location = meeting.location { body += " · \(location)" }
        content.body = body
        content.sound = .default
        content.interruptionLevel = .active
        content.threadIdentifier = "meetings"
        if let url = meeting.joinURL {
            content.categoryIdentifier = Self.categoryIdentifier
            content.userInfo = [Self.joinURLKey: url.absoluteString]
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        return UNNotificationRequest(identifier: Self.requestPrefix + meeting.id, content: content, trigger: trigger)
    }

    private func removeScheduledReminders() async {
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.requestPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)
    }

    /// Sends a sample notification in 5 seconds so the person can check that alerts appear.
    func sendTestNotification() async {
        let content = UNMutableNotificationContent()
        content.title = "Meeting in \(leadMinutes) minutes"
        content.subtitle = "Test reminder from Globe Meet"
        content.body = "This is how your meeting reminders will look."
        content.sound = .default
        let request = UNNotificationRequest(identifier: "globemeet.test",
                                            content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
        try? await center.add(request)
    }

    // MARK: Helpers

    private func registerCategories() {
        let join = UNNotificationAction(identifier: Self.joinActionIdentifier, title: "Join", options: [.foreground])
        let category = UNNotificationCategory(identifier: Self.categoryIdentifier, actions: [join], intentIdentifiers: [])
        center.setNotificationCategories([category])
    }

    /// Finds a video-call link in the event's URL, location, or notes.
    private static func joinURL(for event: EKEvent) -> URL? {
        let knownHosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "facetime.apple.com", "chime.aws"]
        func isCallLink(_ url: URL) -> Bool {
            guard let host = url.host()?.lowercased() else { return false }
            return knownHosts.contains { host == $0 || host.hasSuffix("." + $0) }
        }
        if let url = event.url, isCallLink(url) { return url }

        let text = [event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        guard !text.isEmpty, let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return event.url
        }
        let links = detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url)
        return links.first(where: isCallLink) ?? event.url
    }

    /// Opens the system settings page where notifications or calendar access can be turned back on.
    func openSystemSettings() {
        #if os(macOS)
        let target = hasCalendarAccess
            ? "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
            : "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"
        if let url = URL(string: target) { NSWorkspace.shared.open(url) }
        #else
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #endif
    }
}

/// Shows reminders while the app is open and handles the "Join" button.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        guard action == MeetingReminderService.joinActionIdentifier || action == UNNotificationDefaultActionIdentifier,
              let link = response.notification.request.content.userInfo[MeetingReminderService.joinURLKey] as? String,
              let url = URL(string: link) else { return }
        await MainActor.run {
            #if os(macOS)
            NSWorkspace.shared.open(url)
            #else
            UIApplication.shared.open(url)
            #endif
        }
    }
}
