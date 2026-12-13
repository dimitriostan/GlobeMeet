import SwiftUI

/// Meeting details laid out like an event in the Calendar app:
/// title and location, then starts / ends / time zone / alert, then URL and notes.
struct EventDetailsSheet: View {
    var onDone: () -> Void
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        @Bindable var planner = planner
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $planner.title, prompt: Text("New Event"))
                        .font(.title2.bold())
                        .labelsHidden()
                        .multilineTextAlignment(.leading)
                    TextField("Location", text: $planner.location, prompt: Text("Add Location"))
                }

                Section {
                    DatePicker("Starts", selection: $planner.meetingDate)
                    DatePicker("Ends", selection: endDate, in: planner.meetingDate...)
                    LabeledContent("Time zone") {
                        Text("\(planner.entryPlace.name) · \(planner.entryPlace.utcOffsetLabel(at: planner.meetingDate))")
                    }
                    ForEach(planner.allPlaces.filter { $0.id != planner.entryPlace.id }) { place in
                        LabeledContent("In \(place.name)") {
                            Text(times(in: place))
                                .foregroundStyle(planner.tint(for: place))
                        }
                    }
                    Picker("Alert", selection: $planner.alertMinutes) {
                        Text("None").tag(Int?.none)
                        Text("At time of event").tag(Int?.some(0))
                        Text("5 minutes before").tag(Int?.some(5))
                        Text("10 minutes before").tag(Int?.some(10))
                        Text("15 minutes before").tag(Int?.some(15))
                        Text("30 minutes before").tag(Int?.some(30))
                        Text("1 hour before").tag(Int?.some(60))
                        Text("1 day before").tag(Int?.some(1440))
                    }
                }
                .environment(\.timeZone, planner.entryPlace.timeZone)

                Section {
                    TextField("URL", text: $planner.videoLink, prompt: Text("Add URL or video call link"))
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        #endif
                    TextField("Notes", text: $planner.notes, prompt: Text("Add Notes"), axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Times that work for both") {
                    SuggestedTimesView()
                }
            }
            .formStyle(.grouped)
            .navigationTitle(planner.title.isEmpty ? "New Event" : planner.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark", action: onDone)
                }
            }
        }
    }

    /// The end time; changing it updates the meeting's duration (at least 5 minutes).
    private var endDate: Binding<Date> {
        Binding {
            planner.endDate
        } set: { newEnd in
            planner.durationMinutes = max(5, Int(newEnd.timeIntervalSince(planner.meetingDate) / 60))
        }
    }

    /// Start and end of the meeting in a city, e.g. "Thu, Dec 10, 11:00 – 12:00".
    private func times(in place: Place) -> String {
        "\(planner.shortDateString(planner.meetingDate, in: place)), "
            + "\(planner.timeString(planner.meetingDate, in: place)) – \(planner.timeString(planner.endDate, in: place))"
    }
}

#Preview {
    EventDetailsSheet { }
        .environment(MeetingPlanner())
}
