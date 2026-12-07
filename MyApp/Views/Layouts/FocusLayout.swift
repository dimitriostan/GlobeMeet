import SwiftUI

/// Layout 5 — one big sentence with the answer, controls tucked into a bottom glass bar.
struct FocusLayout: View {
    @Environment(MeetingPlanner.self) private var planner
    @State private var showsDetails = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)

            VStack(spacing: 18) {
                sentenceLine(prefix: "When it’s", place: planner.entryPlace, tint: planner.entryRole.tint)
                Image(systemName: "arrow.down")
                    .font(.title2.bold())
                    .foregroundStyle(.secondary)
                sentenceLine(prefix: "it will be", place: planner.otherPlace,
                             tint: planner.entryRole == .origin ? PlaceRole.destination.tint : PlaceRole.origin.tint)

                HStack(spacing: 8) {
                    ComfortBadge(comfort: planner.comfort(at: planner.otherPlace))
                    if planner.otherDayShift != 0 {
                        Tag(text: planner.dayShiftLabel, symbol: "calendar.badge.exclamationmark", tint: .yellow)
                    }
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal)
            .animation(.snappy, value: planner.meetingDate)

            Spacer(minLength: 20)

            GlassEffectContainer(spacing: 10) {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        PlaceButton(role: .origin, compact: true)
                        SwapPlacesButton()
                        PlaceButton(role: .destination, compact: true)
                    }
                    TimeZoneQuestion()
                        .padding(.horizontal, 6)
                    HStack(spacing: 10) {
                        MeetingTimePicker(showsLabel: false, asksTimeZone: false)
                            .labelsHidden()
                        Spacer(minLength: 0)
                        Button("Details", systemImage: "square.and.pencil") {
                            showsDetails = true
                        }
                        .buttonStyle(.glass)
                    }
                    .padding(.horizontal, 6)
                    ScheduleButton()
                }
                .padding(14)
                .glassEffect(.regular, in: .rect(cornerRadius: 30))
            }
            .padding()
            .frame(maxWidth: 640)
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showsDetails) {
            NavigationStack {
                Form {
                    Section("Meeting") {
                        @Bindable var planner = planner
                        TextField("Title", text: $planner.title)
                        TextField("Video call link", text: $planner.videoLink)
                        TextField("Notes", text: $planner.notes, axis: .vertical)
                            .lineLimit(3...6)
                        DurationPicker()
                    }
                    Section {
                        SuggestedTimesView()
                    }
                }
                .navigationTitle("Details")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") { showsDetails = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            #if os(macOS)
            .frame(minWidth: 420, minHeight: 420)
            #endif
        }
    }

    private func sentenceLine(prefix: String, place: Place, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(prefix)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(planner.timeString(planner.meetingDate, in: place))
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("\(planner.dateString(planner.meetingDate, in: place))")
                .font(.headline)
            Text("in \(place.name)")
                .font(.title2.bold())
                .foregroundStyle(tint)
        }
        .shadow(color: .black.opacity(0.4), radius: 10)
    }
}
