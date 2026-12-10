import SwiftUI
import UserNotifications

@main struct MyApp: App {
    @State private var reminders = MeetingReminderService.shared

    init() {
        // The notification delegate must be set before launch finishes so "Join" taps are handled.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        // Resume meeting reminders even if no window is opened (e.g. when launched at login).
        Task { await MeetingReminderService.shared.start() }
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environment(reminders)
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
            MenuBarLabel()
                .environment(reminders)
        }
        #endif
    }
}
