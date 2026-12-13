import SwiftUI
#if os(iOS) || os(visionOS)
import EventKitUI
#endif

// MARK: - Equal grid

/// Lays items out in rows of `columns`. Every cell has the same width, and the cells in a row share
/// the height of the tallest one, so all the spaces look the same.
struct EqualGrid<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    let columns: Int
    let spacing: CGFloat
    @ViewBuilder let cell: (Item) -> Cell

    var body: some View {
        let columns = max(columns, 1)
        let rows = stride(from: 0, to: items.count, by: columns).map {
            Array(items[$0..<min($0 + columns, items.count)])
        }
        VStack(spacing: spacing) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                let row = rows[rowIndex]
                HStack(spacing: spacing) {
                    ForEach(row) { item in
                        cell(item)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    // Empty cells keep a short last row's spaces the same width as the rows above.
                    ForEach(row.count..<columns, id: \.self) { _ in
                        Color.clear
                            .frame(maxWidth: .infinity)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Place button

/// A glass button showing the chosen place; tapping it opens the city search.
struct PlaceButton: View {
    let role: PlaceRole
    var compact = false

    @Environment(MeetingPlanner.self) private var planner
    @State private var isSearching = false

    private var place: Place {
        role == .origin ? planner.origin : planner.destination
    }

    var body: some View {
        Button {
            isSearching = true
        } label: {
            HStack(spacing: compact ? 8 : 12) {
                Image(systemName: role.symbol)
                    .font(compact ? .body : .title3)
                    .foregroundStyle(role.tint)
                    .frame(width: compact ? 20 : 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(compact ? (role == .origin ? "From" : "To") : role.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(place.name)
                        .font(compact ? .headline : .title3.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if !compact {
                        Text(place.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if !compact {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(compact ? 12 : 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
        .accessibilityLabel("\(role.title): \(place.name)")
        .accessibilityHint("Search for a different place")
        .sheet(isPresented: $isSearching) {
            PlaceSearchSheet(role: role) { selected in
                if role == .origin {
                    planner.setOrigin(selected)
                } else {
                    planner.setDestination(selected)
                }
            }
        }
    }
}

// MARK: - Swap button

struct SwapPlacesButton: View {
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        Button("Swap places", systemImage: "arrow.up.arrow.down") {
            withAnimation(.snappy) { planner.swapPlaces() }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
    }
}

// MARK: - Live clock

/// Shows the current local time at a place and updates every second.
struct LiveClock: View {
    let place: Place
    var style: Font = .title2

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 2) {
                Text(context.date.formatted(Self.format(place, seconds: true)))
                    .font(style.monospacedDigit().weight(.semibold))
                    .contentTransition(.numericText())
                Text("\(Self.dayFormat(place).format(context.date)) · \(place.utcOffsetLabel(at: context.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Current time in \(place.name)")
    }

    static func format(_ place: Place, seconds: Bool) -> Date.FormatStyle {
        var style = Date.FormatStyle.dateTime.hour().minute()
        if seconds { style = style.second() }
        style.timeZone = place.timeZone
        return style
    }

    static func dayFormat(_ place: Place) -> Date.FormatStyle {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = place.timeZone
        return style
    }
}

// MARK: - Meeting time picker

/// Asks which time zone you're scheduling in, then shows the date and time picker for that place.
struct MeetingTimePicker: View {
    var showsLabel = true
    var asksTimeZone = true
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        @Bindable var planner = planner
        VStack(alignment: .leading, spacing: 12) {
            if asksTimeZone {
                TimeZoneQuestion()
            }
            DatePicker(selection: $planner.meetingDate) {
                if showsLabel {
                    Label("Time in \(planner.entryPlace.name)", systemImage: "clock")
                }
            }
            .environment(\.timeZone, planner.entryPlace.timeZone)
            .tint(planner.tint(for: planner.entryPlace))
        }
    }
}

/// "Schedule in which time?" — lets the person type the meeting time in any of the cities' clocks
/// (for example Cupertino time, China time, or an added city's time). One equal option per city.
struct TimeZoneQuestion: View {
    @Environment(MeetingPlanner.self) private var planner

    /// Up to this many options share a row; more wrap onto the next row.
    private static let maxColumns = 4

    var body: some View {
        let places = planner.allPlaces
        VStack(alignment: .leading, spacing: 8) {
            Label("Schedule in which time?", systemImage: "questionmark.bubble.fill")
                .font(.subheadline.weight(.semibold))
            GlassEffectContainer(spacing: 8) {
                EqualGrid(items: places, columns: min(places.count, Self.maxColumns), spacing: 8) { place in
                    option(for: place)
                }
            }
        }
    }

    private func option(for place: Place) -> some View {
        let isSelected = planner.entryPlace.id == place.id
        let tint = planner.tint(for: place)
        return Button {
            withAnimation(.snappy) { planner.setEntryPlace(place) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? tint : .secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(place.name) time")
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    // Offset first so it stays visible if a long country name gets cut off.
                    Text("\(place.utcOffsetLabel(at: planner.meetingDate)) · \(place.detail)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .glassEffect(isSelected ? .regular.tint(tint.opacity(0.35)).interactive() : .regular.interactive(),
                     in: .rect(cornerRadius: 16))
        .accessibilityLabel("Schedule in \(place.name) time")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Quick duration options.
struct DurationPicker: View {
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        @Bindable var planner = planner
        Picker("Duration", selection: $planner.durationMinutes) {
            Text("15 min").tag(15)
            Text("30 min").tag(30)
            Text("45 min").tag(45)
            Text("1 hr").tag(60)
            Text("1.5 hr").tag(90)
            Text("2 hr").tag(120)
        }
    }
}

// MARK: - Result

/// Shows the meeting moment converted to the other place (the one the time wasn't entered in).
struct ConvertedTimeView: View {
    var large = true
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        let other = planner.otherPlace
        let comfort = planner.comfort(at: other)
        VStack(alignment: .leading, spacing: 8) {
            Text("In \(other.name) it will be")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(planner.timeString(planner.meetingDate, in: other))
                .font(large ? .system(size: 52, weight: .bold, design: .rounded) : .title.bold())
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(planner.dateString(planner.meetingDate, in: other))
                .font(.headline)
            HStack(spacing: 8) {
                ComfortBadge(comfort: comfort)
                if planner.otherDayShift != 0 {
                    Tag(text: planner.dayShiftLabel, symbol: "calendar.badge.exclamationmark", tint: .yellow)
                }
            }
            Text(planner.differenceDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy, value: planner.meetingDate)
        .accessibilityElement(children: .combine)
    }
}

struct ComfortBadge: View {
    let comfort: MeetingComfort

    var body: some View {
        Tag(text: comfort.label, symbol: comfort.symbol, tint: comfort.tint)
    }
}

struct Tag: View {
    let text: String
    let symbol: String
    let tint: Color

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(tint)
            .glassEffect(.regular.tint(tint.opacity(0.25)), in: .capsule)
    }
}

extension MeetingComfort {
    var tint: Color {
        switch self {
        case .workHours: .green
        case .stretch: .orange
        case .offHours: .indigo
        }
    }
}

// MARK: - Extra places

/// The extra places as cards showing the meeting time there, plus a big + button to add another place.
struct ExtraPlacesRow: View {
    @Environment(MeetingPlanner.self) private var planner
    @State private var isAdding = false

    var body: some View {
        // Centered when everything fits; scrolls sideways once there are more places than room.
        ViewThatFits(in: .horizontal) {
            cards
            ScrollView(.horizontal) {
                cards
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .sheet(isPresented: $isAdding) {
            PlaceSearchSheet(title: "Add a Place") { place in
                withAnimation(.snappy) { planner.addPlace(place) }
            }
        }
    }

    private var cards: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(Array(planner.extraPlaces.enumerated()), id: \.element.id) { index, place in
                    card(for: place, tint: PlaceRole.extraTint(at: index))
                        .transition(.scale.combined(with: .opacity))
                }
                addButton
            }
            .padding(.horizontal)
            .padding(.vertical, 4)
        }
    }

    private var addButton: some View {
        Button {
            isAdding = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 30, weight: .bold))
                .frame(width: 64, height: 64)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .tint(.orange)
        .help("Add another place")
        .accessibilityLabel("Add a place")
    }

    private func card(for place: Place, tint: Color) -> some View {
        let comfort = planner.comfort(at: place)
        let dayShift = planner.dayShift(at: place)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(place.name)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Button("Remove \(place.name)", systemImage: "xmark.circle.fill") {
                    withAnimation(.snappy) { planner.removePlace(place) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            Text(planner.timeString(planner.meetingDate, in: place))
                .font(.title2.weight(.heavy))
                .monospacedDigit()
                .contentTransition(.numericText())
            Label(dayShift == 0 ? comfort.label : "\(comfort.label) · \(dayShift > 0 ? "Next day" : "Previous day")",
                  systemImage: comfort.symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(comfort.tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(tint.opacity(0.2)), in: .rect(cornerRadius: 20))
        .contextMenu {
            Button("Remove", systemImage: "trash", role: .destructive) {
                withAnimation(.snappy) { planner.removePlace(place) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(place.name), \(planner.timeString(planner.meetingDate, in: place)), \(comfort.label)")
        .accessibilityAction(named: "Remove") { planner.removePlace(place) }
    }
}

// MARK: - Suggested times

/// Chips for start times that are inside work hours for both places.
struct SuggestedTimesView: View {
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        let suggestions = planner.suggestedTimes
        VStack(alignment: .leading, spacing: 8) {
            Label(planner.extraPlaces.isEmpty ? "Best times for both" : "Best times for everyone", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
            if suggestions.isEmpty {
                Text("No overlap in work hours on this day. Look for an orange “Early / Evening” slot instead.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { time in
                            Button {
                                withAnimation(.snappy) { planner.meetingDate = time }
                            } label: {
                                VStack(spacing: 2) {
                                    Text(planner.timeString(time, in: planner.origin))
                                        .font(.subheadline.bold())
                                    Text(planner.timeString(time, in: planner.destination))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 6)
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}

// MARK: - Details

/// Title, video link and notes for the meeting.
struct MeetingDetailsFields: View {
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        @Bindable var planner = planner
        VStack(spacing: 10) {
            TextField("Meeting title", text: $planner.title)
            TextField("Video call link (optional)", text: $planner.videoLink)
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                #endif
            TextField("Notes (optional)", text: $planner.notes, axis: .vertical)
                .lineLimit(2...4)
        }
        .textFieldStyle(.plain)
        .padding(14)
        .background(.black.opacity(0.15), in: .rect(cornerRadius: 14))
    }
}

// MARK: - Schedule

/// Adds the meeting to Calendar. On iPhone/iPad it opens the system event editor
/// pre-filled so the rest of the details can be added; on the Mac it saves and opens Calendar.
struct ScheduleButton: View {
    @Environment(MeetingPlanner.self) private var planner
    @State private var isEditing = false
    @State private var errorMessage: String?
    @State private var didSave = false

    var body: some View {
        HStack(spacing: 10) {
            Button {
                schedule()
            } label: {
                Label("Add to Calendar", systemImage: "calendar.badge.plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .tint(.orange)

            ShareLink(item: planner.shareSummary) {
                Label("Share times", systemImage: "square.and.arrow.up")
                    .labelStyle(.iconOnly)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glass)
        }
        #if os(iOS) || os(visionOS)
        .sheet(isPresented: $isEditing) {
            EventEditView(event: CalendarService.makeEvent(from: planner)) { action in
                isEditing = false
                didSave = action == .saved
            }
            .ignoresSafeArea()
        }
        #endif
        .alert("Couldn’t add the meeting", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Meeting added", isPresented: $didSave) {
            Button("Great") {}
        } message: {
            Text("\(planner.fullString(planner.meetingDate, in: planner.origin))\n\(planner.destination.name): \(planner.fullString(planner.meetingDate, in: planner.destination))")
        }
        .sensoryFeedback(.success, trigger: didSave)
    }

    private func schedule() {
        #if os(macOS)
        Task {
            do {
                try await CalendarService.saveAndOpenCalendar(for: planner)
                didSave = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        #else
        isEditing = true
        #endif
    }
}

// MARK: - Glass card

extension View {
    /// The standard Liquid Glass card used across all layouts.
    func glassCard(padding: CGFloat = 20, cornerRadius: CGFloat = 28) -> some View {
        self
            .padding(padding)
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }
}
