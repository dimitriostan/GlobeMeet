import Foundation
import EventKit
#if os(macOS)
import AppKit
#endif

/// Creates calendar events for planned meetings.
@MainActor
enum CalendarService {
    static let store = EKEventStore()

    /// Builds an unsaved event pre-filled with the meeting details.
    static func makeEvent(from planner: MeetingPlanner) -> EKEvent {
        let event = EKEvent(eventStore: store)
        event.title = planner.title.isEmpty ? "Meeting with \(planner.destination.name)" : planner.title
        event.startDate = planner.meetingDate
        event.endDate = planner.endDate
        // Keep the event anchored to the organizer's zone so Calendar shows it correctly everywhere.
        event.timeZone = planner.origin.timeZone
        event.notes = planner.calendarNotes
        if !planner.location.isEmpty {
            event.location = planner.location
        }
        if let url = URL(string: planner.videoLink), url.scheme != nil {
            event.url = url
        }
        if let minutes = planner.alertMinutes {
            event.addAlarm(EKAlarm(relativeOffset: TimeInterval(-minutes * 60)))
        }
        return event
    }

    #if os(macOS)
    /// On the Mac, saves the event (write-only access) and then opens Calendar so details can be edited there.
    static func saveAndOpenCalendar(for planner: MeetingPlanner) async throws {
        let granted = try await store.requestWriteOnlyAccessToEvents()
        guard granted else { throw CalendarError.accessDenied }
        let event = makeEvent(from: planner)
        event.calendar = store.defaultCalendarForNewEvents
        try store.save(event, span: .thisEvent)
        if let calendarURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
            _ = try? await NSWorkspace.shared.openApplication(at: calendarURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }
    #endif

    enum CalendarError: LocalizedError {
        case accessDenied

        var errorDescription: String? {
            "Calendar access was denied. You can allow it in System Settings › Privacy & Security › Calendars."
        }
    }
}
