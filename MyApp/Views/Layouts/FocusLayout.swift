import SwiftUI

/// The app's layout: one equal card per city showing the meeting time there, and a bottom glass bar
/// with an equal slot per city (From, To, each added city, and + to add another) plus the time controls.
struct FocusLayout: View {
    @Environment(MeetingPlanner.self) private var planner
    @State private var showsDetails = false
    @State private var cardsWidth: CGFloat = 900

    /// Up to this many cards or slots share a row; more wrap onto the next row.
    private static let maxColumns = 4

    /// The phone gets a tighter bottom bar; the Mac keeps its roomier one.
    private static var isPhone: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone
        #else
        false
        #endif
    }

    /// One size for every card's time, chosen so the longest time ("10:00 AM") fits the card width.
    /// Using the same size everywhere keeps all the cards identical, however long each time is.
    private var timeFontSize: CGFloat {
        let columns = CGFloat(min(cities.count, Self.maxColumns))
        let cardWidth = (cardsWidth - 12 * (columns - 1)) / columns
        // "10:00 AM" in this font is about 4.8× the font size wide; 28 is the card's side padding.
        // Capped at 44 so the cards stay short and leave the globe visible.
        return min(44, max(24, (cardWidth - 28) / 4.8))
    }

    var body: some View {
        VStack(spacing: 0) {
            // The cards sit near the top so the globe shows between them and the bottom bar.
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Text("Meeting time")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    if planner.isLive {
                        Tag(text: "Live", symbol: "dot.radiowaves.left.and.right", tint: .green)
                    }
                }

                GlassEffectContainer(spacing: 12) {
                    EqualGrid(items: cities, columns: min(cities.count, Self.maxColumns), spacing: 12) { city in
                        CityTimeCard(city: city, timeFontSize: timeFontSize)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cardsWidth = $0 }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .frame(maxWidth: 1000)
            .animation(.snappy, value: planner.meetingDate)
            .animation(.snappy, value: planner.extraPlaces)

            Spacer(minLength: 20)

            GlassEffectContainer(spacing: 10) {
                VStack(spacing: 10) {
                    EqualGrid(items: slots, columns: min(slots.count, Self.maxColumns), spacing: 10) { slot in
                        switch slot {
                        case .origin: PlaceButton(role: .origin, compact: true)
                        case .destination: PlaceButton(role: .destination, compact: true)
                        case .extra(let place, let index): ExtraPlaceButton(place: place, tint: PlaceRole.extraTint(at: index))
                        case .add: AddPlaceButton()
                        }
                    }
                    TimeZoneQuestion()
                        .padding(.horizontal, 6)
                    HStack(spacing: 10) {
                        MeetingTimePicker(showsLabel: false, asksTimeZone: false)
                            .labelsHidden()
                        Spacer(minLength: 0)
                        SwapPlacesButton()
                            .help(planner.extraPlaces.isEmpty ? "Swap From and To" : "Move every city along one place")
                        Button("Details", systemImage: "square.and.pencil") {
                            showsDetails = true
                        }
                        #if os(iOS)
                        // There's no room for the word on a phone; with it the button stretches tall.
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.circle)
                        #endif
                        .buttonStyle(.glass)
                    }
                    .padding(.horizontal, 6)
                    ScheduleButton()
                }
                .padding(Self.isPhone ? 12 : 14)
                .glassEffect(.regular, in: .rect(cornerRadius: 30))
            }
            .padding(Self.isPhone ? 10 : 16)
            .frame(maxWidth: 760)
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showsDetails) {
            EventDetailsSheet { showsDetails = false }
                .presentationDetents([.medium, .large])
                #if os(macOS)
                .frame(minWidth: 460, minHeight: 560)
                #endif
        }
    }

    /// Every city in the meeting, in order, with its color.
    private var cities: [CityTimeCard.City] {
        planner.allPlaces.map { place in
            CityTimeCard.City(place: place, tint: planner.tint(for: place), isEntry: place.id == planner.entryPlace.id)
        }
    }

    /// One slot per city in the bottom bar, then the + slot.
    private var slots: [PlaceSlot] {
        [.origin, .destination]
            + planner.extraPlaces.enumerated().map { PlaceSlot.extra($0.element, index: $0.offset) }
            + [.add]
    }
}

// MARK: - City card

/// The meeting time in one city. Every city, main or added, uses the same card.
private struct CityTimeCard: View {
    struct City: Identifiable {
        let place: Place
        let tint: Color
        /// True for the city whose clock the meeting time is entered in.
        let isEntry: Bool
        var id: String { place.id }
    }

    let city: City
    let timeFontSize: CGFloat
    @Environment(MeetingPlanner.self) private var planner

    var body: some View {
        let place = city.place
        let dayShift = planner.dayShift(at: place)
        // Kept compact (name, time, then date and badges on one line) so the cards don't cover the globe.
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(city.tint)
                    .frame(width: 8, height: 8)
                Text(place.name)
                    .font(.headline)
                    .foregroundStyle(city.tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if city.isEntry {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help("Scheduling in this time")
                        .accessibilityLabel("Scheduling in this time")
                }
            }
            Text(planner.timeString(planner.meetingDate, in: place))
                .font(.system(size: timeFontSize, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                // Only a fallback for unusual locales; normally the size above already fits.
                .minimumScaleFactor(0.6)
            // Date and badges share one line when they fit; otherwise the badges drop below the date.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    date
                    badges(dayShift: dayShift)
                }
                VStack(spacing: 4) {
                    date
                    HStack(spacing: 6) { badges(dayShift: dayShift) }
                }
            }
            .lineLimit(1)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(.regular.tint(city.tint.opacity(0.15)), in: .rect(cornerRadius: 26))
        .shadow(color: .black.opacity(0.3), radius: 10)
        .accessibilityElement(children: .combine)
    }

    private var date: some View {
        Text(planner.shortDateString(planner.meetingDate, in: city.place))
            .font(.subheadline.weight(.semibold))
    }

    @ViewBuilder
    private func badges(dayShift: Int) -> some View {
        ComfortBadge(comfort: planner.comfort(at: city.place))
        if dayShift != 0 {
            // Short form ("+1 day") so it fits next to the comfort badge in a narrow card.
            Tag(text: dayShift > 0 ? "+1 day" : "−1 day", symbol: "calendar.badge.exclamationmark", tint: .yellow)
                .help(dayShift > 0 ? "Next day" : "Previous day")
        }
    }
}

// MARK: - Bottom bar slots

private enum PlaceSlot: Identifiable {
    case origin
    case destination
    case extra(Place, index: Int)
    case add

    var id: String {
        switch self {
        case .origin: "origin"
        case .destination: "destination"
        case .extra(let place, _): "extra-\(place.id)"
        case .add: "add"
        }
    }
}

/// An added city's slot, styled like the From and To buttons: tap to change the city, ⓧ to remove it.
private struct ExtraPlaceButton: View {
    let place: Place
    let tint: Color

    @Environment(MeetingPlanner.self) private var planner
    @State private var isChanging = false

    var body: some View {
        Button {
            isChanging = true
        } label: {
            HStack(spacing: 8) {
                // Not "mappin.circle.fill": a white pin in a red circle reads as a warning "!".
                Image(systemName: "mappin.and.ellipse")
                    .font(.body)
                    .foregroundStyle(tint)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Also")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(place.name)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
        .overlay(alignment: .topTrailing) {
            Button("Remove \(place.name)", systemImage: "xmark.circle.fill") {
                withAnimation(.snappy) { planner.removePlace(place) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .padding(8)
        }
        .contextMenu {
            Button("Change City", systemImage: "magnifyingglass") { isChanging = true }
            Button("Remove", systemImage: "trash", role: .destructive) {
                withAnimation(.snappy) { planner.removePlace(place) }
            }
        }
        .accessibilityLabel("Also: \(place.name)")
        .accessibilityHint("Search for a different place")
        .sheet(isPresented: $isChanging) {
            PlaceSearchSheet(title: "Change City") { selected in
                withAnimation(.snappy) { planner.replacePlace(place, with: selected) }
            }
        }
    }
}

/// The big + slot that adds another city.
private struct AddPlaceButton: View {
    @Environment(MeetingPlanner.self) private var planner
    @State private var isAdding = false

    var body: some View {
        Button {
            isAdding = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 28, weight: .bold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 6)
                .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.roundedRectangle(radius: 20))
        .tint(.orange)
        .help("Add another city")
        .accessibilityLabel("Add a city")
        .sheet(isPresented: $isAdding) {
            PlaceSearchSheet(title: "Add a City") { place in
                withAnimation(.snappy) { planner.addPlace(place) }
            }
        }
    }
}

#Preview("Two cities") {
    FocusLayout()
        .environment(MeetingPlanner(origin: .newYork, destination: .shanghai, extraPlaces: [],
                                    meetingDate: .now, entryRole: .origin))
        .background(Color.black)
        .preferredColorScheme(.dark)
        .frame(width: 1000, height: 820)
}

#Preview("Four cities") {
    FocusLayout()
        .environment(MeetingPlanner(origin: .newYork, destination: .shanghai,
                                    extraPlaces: [Place.popular[16], Place.popular[11]],
                                    meetingDate: .now, entryRole: .origin,
                                    entryExtraID: Place.popular[11].id))
        .background(Color.black)
        .preferredColorScheme(.dark)
        .frame(width: 1000, height: 820)
}
