import SwiftUI
#if os(macOS)
import ServiceManagement
#endif

/// Settings and status for "notify me before every meeting on my calendar".
struct MeetingRemindersView: View {
    @Environment(MeetingReminderService.self) private var reminders
    @Environment(\.dismiss) private var dismiss
    @State private var isWorking = false
    @State private var sentTest = false
    #if os(macOS)
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    #endif

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: Binding(get: { reminders.isEnabled }, set: setEnabled)) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Remind me before every meeting")
                                Text("Covers all events with a start time in your calendars.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "bell.badge.fill").foregroundStyle(.orange)
                        }
                    }
                    .disabled(isWorking)

                    @Bindable var reminders = reminders
                    Picker("Notify me", selection: $reminders.leadMinutes) {
                        Text("5 minutes before").tag(5)
                        Text("10 minutes before").tag(10)
                        Text("15 minutes before").tag(15)
                        Text("30 minutes before").tag(30)
                    }
                    .disabled(!reminders.isEnabled)
                }

                if reminders.isEnabled {
                    statusSection
                }

                #if os(macOS)
                Section {
                    Toggle("Open Globe Meet at login", isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin))
                } footer: {
                    Text("Keeps reminders up to date after you restart your Mac. Globe Meet stays in the menu bar when you close its window.")
                }
                #endif

                if reminders.isEnabled && reminders.hasCalendarAccess {
                    upcomingSection
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Meeting Reminders")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .task {
                await reminders.refreshPermissionStatus()
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 560)
        #endif
    }

    // MARK: Sections

    private var statusSection: some View {
        Section("Status") {
            statusRow("Calendar access", ok: reminders.hasCalendarAccess)
            statusRow("Notifications allowed", ok: reminders.hasNotificationAccess)

            if let problem = reminders.problem {
                VStack(alignment: .leading, spacing: 8) {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                    Button("Open System Settings") { reminders.openSystemSettings() }
                }
            } else if reminders.isWorking {
                LabeledContent("Reminders scheduled", value: "\(reminders.scheduledCount)")
                if let lastSync = reminders.lastSync {
                    LabeledContent("Last checked", value: lastSync.formatted(date: .omitted, time: .shortened))
                }
            }

            HStack {
                Button("Sync Now", systemImage: "arrow.clockwise") {
                    Task { await reminders.sync() }
                }
                Spacer()
                Button(sentTest ? "Arrives in 5 seconds…" : "Send Test Notification", systemImage: "bell") {
                    sentTest = true
                    Task {
                        await reminders.sendTestNotification()
                        try? await Task.sleep(for: .seconds(6))
                        sentTest = false
                    }
                }
                .disabled(!reminders.hasNotificationAccess || sentTest)
            }
        }
    }

    private var upcomingSection: some View {
        Section("Next 7 days") {
            if reminders.upcoming.isEmpty {
                Text("No upcoming meetings found.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(reminders.upcoming.prefix(25)) { meeting in
                    MeetingRow(meeting: meeting, leadMinutes: reminders.leadMinutes)
                }
            }
        }
    }

    private func statusRow(_ title: String, ok: Bool) -> some View {
        LabeledContent(title) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(ok ? .green : .red)
                .accessibilityLabel(ok ? "Yes" : "No")
        }
    }

    // MARK: Actions

    private func setEnabled(_ on: Bool) {
        if on {
            isWorking = true
            Task {
                await reminders.enable()
                isWorking = false
            }
        } else {
            reminders.disable()
        }
    }

    #if os(macOS)
    private func setOpensAtLogin(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            SMAppService.openSystemSettingsLoginItems()
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
    #endif
}

/// One meeting in the upcoming list.
struct MeetingRow: View {
    let meeting: UpcomingMeeting
    let leadMinutes: Int

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(meeting.calendarColor)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.title)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(meeting.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())) · \(meeting.calendarTitle)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Reminder at \(meeting.start.addingTimeInterval(TimeInterval(-leadMinutes * 60)).formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
            Spacer(minLength: 0)
            if let url = meeting.joinURL {
                Link(destination: url) {
                    Label("Join", systemImage: "video.fill")
                }
                .buttonStyle(.glass)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
