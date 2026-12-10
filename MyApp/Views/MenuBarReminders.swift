#if os(macOS)
import SwiftUI

/// The menu bar menu: shows the next meetings and keeps Globe Meet running so reminders stay in sync.
struct MenuBarReminders: View {
    @Environment(MeetingReminderService.self) private var reminders
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if !reminders.isEnabled {
            Text("Meeting reminders are off")
        } else if let problem = reminders.problem {
            Text(problem)
        } else if reminders.upcoming.isEmpty {
            Text("No meetings in the next 7 days")
        } else {
            Text("Reminding you \(reminders.leadMinutes) min before each meeting")
            Divider()
            ForEach(reminders.upcoming.prefix(6)) { meeting in
                if let url = meeting.joinURL {
                    Link(destination: url) {
                        Text("\(timeLabel(meeting.start))  \(meeting.title)  — Join")
                    }
                } else {
                    Text("\(timeLabel(meeting.start))  \(meeting.title)")
                }
            }
        }

        Divider()
        Button("Open Globe Meet") {
            openWindow(id: "main")
            NSApp.activate()
        }
        Button("Sync Now") {
            Task { await reminders.sync() }
        }
        .disabled(!reminders.isEnabled)
        Divider()
        Button("Quit Globe Meet") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private func timeLabel(_ date: Date) -> String {
        Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }
}

/// Menu bar icon: a bell that shows the minutes until the next meeting when it's within the hour.
struct MenuBarLabel: View {
    @Environment(MeetingReminderService.self) private var reminders

    var body: some View {
        // Driven by the service's minute clock rather than a TimelineView: a TimelineView inside a
        // MenuBarExtra label re-renders in a loop and hangs the app at launch.
        if let next = reminders.nextMeeting, reminders.isEnabled {
            let minutes = Int(next.start.timeIntervalSince(reminders.currentMinute) / 60)
            if minutes < 60 {
                Label("\(max(minutes, 0))m", systemImage: "bell.badge.fill")
                    .labelStyle(.titleAndIcon)
            } else {
                Image(systemName: "bell.fill")
            }
        } else {
            Image(systemName: reminders.isEnabled ? "bell.fill" : "bell.slash")
        }
    }
}
#endif
