import SwiftUI

/// Layout 4 — two 24-hour strips lined up so you can see both days at once and tap an hour.
struct TimelineLayout: View {
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                GlassEffectContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        PlaceButton(role: .origin, compact: true)
                        SwapPlacesButton()
                        PlaceButton(role: .destination, compact: true)
                    }
                }

                ExtraPlacesRow()

                VStack(alignment: .leading, spacing: 14) {
                    Label("Tap an hour", systemImage: "hand.tap")
                        .font(.headline)
                    legend
                    HourStrip()
                    MeetingTimePicker()
                    DurationPicker()
                        .pickerStyle(.segmented)
                }
                .glassCard()

                ConvertedTimeView(large: false)
                    .glassCard()

                VStack(spacing: 12) {
                    MeetingDetailsFields()
                    ScheduleButton()
                }
                .glassCard()
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
    }

    private var legend: some View {
        HStack(spacing: 10) {
            ForEach([MeetingComfort.workHours, .stretch, .offHours], id: \.label) { comfort in
                HStack(spacing: 4) {
                    Circle().fill(comfort.tint).frame(width: 8, height: 8)
                    Text(comfort.label).font(.caption2)
                }
            }
        }
        .foregroundStyle(.secondary)
    }
}

/// Two aligned rows of hours: origin on top, destination underneath.
private struct HourStrip: View {
    @Environment(MeetingPlanner.self) private var planner

    private var hours: [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = planner.origin.timeZone
        let start = calendar.startOfDay(for: planner.meetingDate)
        return (0..<24).map { start.addingTimeInterval(TimeInterval($0 * 3600)) }
    }

    private var selectedHourStart: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = planner.origin.timeZone
        return calendar.dateInterval(of: .hour, for: planner.meetingDate)?.start ?? planner.meetingDate
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        rowLabel(planner.origin, tint: .cyan)
                        rowLabel(planner.destination, tint: .orange)
                    }
                    .frame(width: 92, alignment: .leading)

                    HStack(spacing: 4) {
                        ForEach(hours, id: \.self) { hour in
                            hourColumn(hour)
                                .id(hour)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selectedHourStart, anchor: .center) }
            .onChange(of: planner.origin) {
                proxy.scrollTo(selectedHourStart, anchor: .center)
            }
        }
    }

    private func rowLabel(_ place: Place, tint: Color) -> some View {
        Text(place.name)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .frame(height: 52)
    }

    private func hourColumn(_ hour: Date) -> some View {
        let isSelected = hour == selectedHourStart
        return Button {
            withAnimation(.snappy) {
                // Keep any minutes already chosen (e.g. 9:30) when jumping to a new hour.
                let minutes = planner.meetingDate.timeIntervalSince(selectedHourStart)
                planner.meetingDate = hour.addingTimeInterval(minutes)
            }
        } label: {
            VStack(spacing: 6) {
                cell(hour, place: planner.origin, isSelected: isSelected)
                cell(hour, place: planner.destination, isSelected: isSelected)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(planner.timeString(hour, in: planner.origin)) in \(planner.origin.name), \(planner.timeString(hour, in: planner.destination)) in \(planner.destination.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func cell(_ hour: Date, place: Place, isSelected: Bool) -> some View {
        let comfort = planner.comfort(at: place, for: hour)
        var hourStyle = Date.FormatStyle.dateTime.hour(.defaultDigits(amPM: .abbreviated))
        hourStyle.timeZone = place.timeZone
        let isMidnight = planner.hour(of: hour, in: place.timeZone) == 0
        return VStack(spacing: 2) {
            Text(hour.formatted(hourStyle))
                .font(.caption.bold())
                .monospacedDigit()
            Text(isMidnight ? planner.shortDateString(hour, in: place) : " ")
                .font(.system(size: 8))
                .lineLimit(1)
        }
        .frame(width: 52, height: 52)
        .background(comfort.tint.opacity(isSelected ? 0.9 : 0.35), in: .rect(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .stroke(isSelected ? Color.white : .clear, lineWidth: 2)
        }
    }
}

#Preview {
    ZStack {
        GlobeBackground()
        TimelineLayout()
    }
    .environment(MeetingPlanner(origin: .cupertino, destination: .shanghai, entryRole: .destination))
    .preferredColorScheme(.dark)
}
