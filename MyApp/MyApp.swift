import SwiftUI
import UserNotifications

@main struct MyApp: App {
    @State private var reminders = MeetingReminderService.shared
    /// Shared by the window and the menu bar so both show the same two places.
    @State private var planner: MeetingPlanner
    #if os(macOS)
    @State private var menuBarClock: MenuBarClock
    #endif

    init() {
        // The notification delegate must be set before launch finishes so "Join" taps are handled.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        // Resume meeting reminders even if no window is opened (e.g. when launched at login).
        Task { await MeetingReminderService.shared.start() }

        let planner = MeetingPlanner()
        _planner = State(initialValue: planner)
        #if os(macOS)
        let clock = MenuBarClock(planner: planner, reminders: .shared)
        _menuBarClock = State(initialValue: clock)
        Task { await clock.run() }
        #endif
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environment(reminders)
                .environment(planner)
        }
        #if os(macOS)
        .defaultSize(width: 1000, height: 760)
        #endif

        #if os(macOS)
        // Keeps Globe Meet running in the menu bar so reminders stay in sync after the window closes.
        MenuBarExtra {
            MenuBarReminders()
                .environment(reminders)
        } label: {
            MenuBarLabel(clock: menuBarClock)
        }
        #endif
    }
}
