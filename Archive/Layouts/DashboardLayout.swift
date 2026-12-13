import SwiftUI

/// Layout 3 — a tile dashboard with clocks, difference, day shift and work-hour status.
struct DashboardLayout: View {
    @Environment(MeetingPlanner.self) private var planner

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 12)]

    var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        PlaceButton(role: .origin, compact: true)
                        SwapPlacesButton()
                        PlaceButton(role: .destination, compact: true)
                    }

                    ExtraPlacesRow()

                    LazyVGrid(columns: columns, spacing: 12) {
                        Tile(title: "\(planner.origin.name) now", symbol: "clock", tint: .cyan) {
                            LiveClock(place: planner.origin)
                        }
                        Tile(title: "\(planner.destination.name) now", symbol: "clock.fill", tint: .orange) {
                            LiveClock(place: planner.destination)
                        }
                        Tile(title: "Difference", symbol: "plusminus", tint: .purple) {
                            Text(differenceText)
                                .font(.title2.bold())
                                .monospacedDigit()
                            Text(planner.destination.utcOffsetLabel(at: planner.meetingDate) + " vs " + planner.origin.utcOffsetLabel(at: planner.meetingDate))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Tile(title: "Day", symbol: "calendar", tint: .yellow) {
                            Text(planner.dayShift == 0 ? "Same day" : planner.dayShift > 0 ? "+1 day" : "−1 day")
                                .font(.title2.bold())
                            Text(planner.shortDateString(planner.meetingDate, in: planner.destination))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Label("Meeting time", systemImage: "calendar.badge.clock")
                            .font(.headline)
                        MeetingTimePicker(showsLabel: false)
                            .labelsHidden()
                        DurationPicker()
                            .pickerStyle(.segmented)
                        HStack(alignment: .top, spacing: 12) {
                            sideSummary(planner.origin)
                            sideSummary(planner.destination)
                        }
                        SuggestedTimesView()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()

                    VStack(spacing: 12) {
                        MeetingDetailsFields()
                        ScheduleButton()
                    }
                    .glassCard()
                }
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
    }

    private var differenceText: String {
        let value = planner.hourDifference
        let formatted = value == value.rounded() ? String(Int(abs(value))) : String(format: "%.1f", abs(value))
        return value == 0 ? "0 h" : "\(value > 0 ? "+" : "−")\(formatted) h"
    }

    private func sideSummary(_ place: Place) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(place.name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(planner.timeString(planner.meetingDate, in: place))
                .font(.title3.bold())
                .monospacedDigit()
            ComfortBadge(comfort: planner.comfort(at: place))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct Tile<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
            content
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .glassCard(padding: 14, cornerRadius: 22)
    }
}
