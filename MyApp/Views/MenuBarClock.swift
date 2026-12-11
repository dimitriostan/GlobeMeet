#if os(macOS)
import SwiftUI
import AppKit
import Observation

/// Draws the menu bar item: the reminder bell next to the current time in both places, one above the other.
///
/// A MenuBarExtra label only shows a single image or line of text, so the stacked layout is rendered
/// into an image. It's redrawn only when a shown value changes (each minute, or when a place changes),
/// and the label keeps showing the same image object in between, so the menu bar never re-renders in a loop.
@MainActor
@Observable
final class MenuBarClock {
    private(set) var image: NSImage?

    @ObservationIgnored private let planner: MeetingPlanner
    @ObservationIgnored private let reminders: MeetingReminderService

    init(planner: MeetingPlanner, reminders: MeetingReminderService) {
        self.planner = planner
        self.reminders = reminders
    }

    /// Redraws whenever the places, the minute, or the next meeting changes. Runs for the life of the app.
    func run() async {
        let planner = planner
        let reminders = reminders
        let states = Observations { @MainActor in
            State(origin: planner.origin, destination: planner.destination,
                  minute: reminders.currentMinute, remindersOn: reminders.isEnabled,
                  minutesToNextMeeting: reminders.nextMeeting.map {
                      Int($0.start.timeIntervalSince(reminders.currentMinute) / 60)
                  })
        }
        for await state in states {
            image = Self.render(state)
        }
    }

    struct State: Equatable, Sendable {
        let origin: Place
        let destination: Place
        let minute: Date
        let remindersOn: Bool
        let minutesToNextMeeting: Int?
    }

    private static func render(_ state: State) -> NSImage? {
        let renderer = ImageRenderer(content: Label(state: state))
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        let image = renderer.nsImage
        // Template images take the menu bar's own text color in light and dark mode.
        image?.isTemplate = true
        image?.accessibilityDescription = "\(state.origin.name) \(time(state.minute, in: state.origin)), "
            + "\(state.destination.name) \(time(state.minute, in: state.destination))"
        return image
    }

    private static func time(_ date: Date, in place: Place) -> String {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = place.timeZone
        return date.formatted(style)
    }

    /// The drawn content: bell (with a countdown when a meeting is within the hour) and two rows of times.
    fileprivate struct Label: View {
        let state: State

        var body: some View {
            HStack(spacing: 5) {
                bell
                Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 0) {
                    row(state.origin)
                    row(state.destination)
                }
                .font(.system(size: 9, weight: .medium))
                .monospacedDigit()
            }
            .foregroundStyle(.black)
            .frame(height: 22)
            .fixedSize()
        }

        @ViewBuilder
        private var bell: some View {
            if state.remindersOn, let minutes = state.minutesToNextMeeting, minutes < 60 {
                HStack(spacing: 2) {
                    Image(systemName: "bell.badge.fill")
                    Text("\(max(minutes, 0))m")
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                }
                .font(.system(size: 13))
            } else {
                Image(systemName: state.remindersOn ? "bell.fill" : "bell.slash")
                    .font(.system(size: 13))
            }
        }

        private func row(_ place: Place) -> some View {
            GridRow {
                Text(place.name)
                    .lineLimit(1)
                Text(time(state.minute, in: place))
                    .gridColumnAlignment(.trailing)
            }
        }
    }
}
#endif
