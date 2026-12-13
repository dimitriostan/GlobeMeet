#if os(macOS)
import SwiftUI
import AppKit
import Observation

/// Draws the menu bar item: the reminder bell next to the current time in two places, one above the other.
/// With more than two places, it rotates through them two at a time (From and To first, then the added places).
///
/// A MenuBarExtra label only shows a single image or line of text, so the stacked layout is rendered
/// into an image. It's redrawn only when a shown value changes (each minute, each rotation, or when a place
/// changes), and the label keeps showing the same image object in between, so the menu bar never re-renders
/// in a loop.
@MainActor
@Observable
final class MenuBarClock {
    private(set) var image: NSImage?
    /// Counts rotation steps; the page shown is this modulo the number of pages.
    private var rotationStep = 0

    @ObservationIgnored private let planner: MeetingPlanner
    @ObservationIgnored private let reminders: MeetingReminderService

    /// How long each pair of places stays in the menu bar before switching to the next pair.
    private static let secondsPerPage = 5

    init(planner: MeetingPlanner, reminders: MeetingReminderService) {
        self.planner = planner
        self.reminders = reminders
    }

    /// Redraws whenever the places, the minute, the page, or the next meeting changes. Runs for the life of the app.
    func run() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.rotate() }
            group.addTask { await self.redraw() }
        }
    }

    private func rotate() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Self.secondsPerPage))
            // Only step when there's more than one page, so a two-place menu bar never redraws needlessly.
            if planner.allPlaces.count > 2 { rotationStep &+= 1 }
        }
    }

    private func redraw() async {
        let planner = planner
        let reminders = reminders
        let states = Observations { @MainActor in
            let pages = Self.pages(of: planner.allPlaces)
            return State(pages: pages, currentPage: self.rotationStep % pages.count,
                         minute: reminders.currentMinute, remindersOn: reminders.isEnabled,
                         minutesToNextMeeting: reminders.nextMeeting.map {
                             Int($0.start.timeIntervalSince(reminders.currentMinute) / 60)
                         })
        }
        var lastState: State?
        for await state in states where state != lastState {
            lastState = state
            image = Self.render(state)
        }
    }

    /// Splits the places into pairs: [From, To], [added 1, added 2], … (the last page may hold one place).
    private static func pages(of places: [Place]) -> [[Place]] {
        stride(from: 0, to: places.count, by: 2).map { Array(places[$0..<min($0 + 2, places.count)]) }
    }

    struct State: Equatable, Sendable {
        let pages: [[Place]]
        let currentPage: Int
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
        image?.accessibilityDescription = state.pages[state.currentPage]
            .map { "\($0.name) \(time(state.minute, in: $0))" }
            .joined(separator: ", ")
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
                // Every page is laid out on top of the others and only the current one is visible,
                // so the item is always as wide as the widest page and doesn't jump as it rotates.
                ZStack(alignment: .leading) {
                    ForEach(state.pages.indices, id: \.self) { index in
                        page(state.pages[index])
                            .opacity(index == state.currentPage ? 1 : 0)
                    }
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

        private func page(_ places: [Place]) -> some View {
            Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 0) {
                ForEach(places) { place in
                    GridRow {
                        Text(place.name)
                            .lineLimit(1)
                        Text(time(state.minute, in: place))
                            .gridColumnAlignment(.trailing)
                    }
                }
            }
        }
    }
}
#endif
