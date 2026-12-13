import SwiftUI

/// Which side of the meeting a place belongs to.
enum PlaceRole {
    case origin
    case destination

    var title: String {
        switch self {
        case .origin: "Your location"
        case .destination: "Meeting with"
        }
    }

    var symbol: String {
        switch self {
        case .origin: "house.fill"
        case .destination: "airplane"
        }
    }

    var tint: Color {
        switch self {
        case .origin: .cyan
        case .destination: .orange
        }
    }

    /// Colors for the extra places, in the order they were added; repeats after the last one.
    static func extraTint(at index: Int) -> Color {
        let palette: [Color] = [.pink, .green, .purple, .yellow, .mint, .indigo, .red, .teal]
        return palette[index % palette.count]
    }
}

extension MeetingPlanner {
    /// The color used for a place everywhere in the app: From is cyan, To is orange, added places use their own color.
    func tint(for place: Place) -> Color {
        if place.id == origin.id { return PlaceRole.origin.tint }
        if place.id == destination.id { return PlaceRole.destination.tint }
        if let index = extraPlaces.firstIndex(where: { $0.id == place.id }) { return PlaceRole.extraTint(at: index) }
        return .secondary
    }
}

/// Lets the person search any city in the world or pick a popular business hub.
struct PlaceSearchSheet: View {
    let title: String
    let onSelect: (Place) -> Void

    init(role: PlaceRole, onSelect: @escaping (Place) -> Void) {
        self.init(title: role.title, onSelect: onSelect)
    }

    init(title: String, onSelect: @escaping (Place) -> Void) {
        self.title = title
        self.onSelect = onSelect
    }

    @State private var search = PlaceSearch()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if !search.results.isEmpty {
                    Section("Search results") {
                        ForEach(search.results) { place in
                            row(for: place)
                        }
                    }
                }
                Section(search.query.isEmpty ? "Popular cities" : "Matching cities") {
                    ForEach(search.popularMatches) { place in
                        row(for: place)
                    }
                }
            }
            .overlay {
                if search.popularMatches.isEmpty && search.results.isEmpty && !search.isSearching {
                    ContentUnavailableView.search(text: search.query)
                }
            }
            .searchable(text: $search.query, prompt: "City, country or address")
            .task(id: search.query) {
                await search.search()
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                if search.isSearching {
                    ToolbarItem(placement: .primaryAction) {
                        ProgressView()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 520)
        #endif
    }

    private func row(for place: Place) -> some View {
        Button {
            onSelect(place)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.headline)
                    Text(place.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                TimelineView(.everyMinute) { context in
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.date.formatted(Self.timeStyle(place)))
                            .font(.subheadline.monospacedDigit())
                        Text(place.utcOffsetLabel(at: context.date))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private static func timeStyle(_ place: Place) -> Date.FormatStyle {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = place.timeZone
        return style
    }
}
