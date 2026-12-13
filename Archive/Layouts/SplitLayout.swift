import SwiftUI

/// Layout 2 — the two cities side by side, each with its live clock and meeting time.
struct SplitLayout: View {
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                GlassEffectContainer(spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        column(for: .origin)
                        column(for: .destination)
                    }
                    .overlay(alignment: .top) {
                        SwapPlacesButton()
                            .offset(y: 28)
                    }
                }

                ExtraPlacesRow()

                VStack(alignment: .leading, spacing: 14) {
                    MeetingTimePicker()
                    DurationPicker()
                        .pickerStyle(.segmented)
                    Text(planner.differenceDescription)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    SuggestedTimesView()
                }
                .glassCard()

                VStack(spacing: 12) {
                    MeetingDetailsFields()
                    ScheduleButton()
                }
                .glassCard()
            }
            .padding()
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
    }

    private func column(for role: PlaceRole) -> some View {
        let place = role == .origin ? planner.origin : planner.destination
        return VStack(alignment: .leading, spacing: 14) {
            PlaceButton(role: role, compact: true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Now")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                LiveClock(place: place, style: .title3)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Meeting")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(planner.timeString(planner.meetingDate, in: place))
                    .font(.system(.title, design: .rounded).bold())
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(planner.shortDateString(planner.meetingDate, in: place))
                    .font(.subheadline)
                ComfortBadge(comfort: planner.comfort(at: place))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular.tint(role.tint.opacity(0.12)), in: .rect(cornerRadius: 24))
        .animation(.snappy, value: planner.meetingDate)
    }
}

#Preview {
    SplitLayout()
        .environment(MeetingPlanner(origin: .newYork, destination: .shanghai,
                                    extraPlaces: [Place.popular[16], Place.popular[11]],
                                    meetingDate: .now, entryRole: .origin))
        .background(Color.black)
        .preferredColorScheme(.dark)
        .frame(width: 1000, height: 760)
}
