import Foundation
import MapKit
import Observation

/// Searches Apple Maps for cities worldwide and resolves their time zones.
@Observable
final class PlaceSearch {
    var query = ""
    private(set) var results: [Place] = []
    private(set) var isSearching = false

    /// Built-in cities that match the query, shown instantly while the online search runs.
    var popularMatches: [Place] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return Place.popular }
        return Place.popular.filter {
            $0.name.localizedStandardContains(trimmed) || $0.detail.localizedStandardContains(trimmed)
        }
    }

    /// Runs a debounced search. Call from `.task(id: query)` so typing cancels earlier searches.
    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2 else {
            results = []
            return
        }

        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }

        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        request.resultTypes = [.address, .pointOfInterest]

        do {
            let response = try await MKLocalSearch(request: request).start()
            guard !Task.isCancelled else { return }
            let popularIDs = Set(popularMatches.map(\.id))
            var seen = Set<String>()
            results = response.mapItems.compactMap(Self.place(from:)).filter { place in
                // Drop duplicates and cities already listed in the popular section.
                guard !popularIDs.contains(place.id) else { return false }
                return seen.insert(place.id).inserted
            }
        } catch {
            results = []
        }
    }

    private static func place(from item: MKMapItem) -> Place? {
        guard let zone = item.timeZone else { return nil }
        let address = item.addressRepresentations
        let name = address?.cityName ?? item.name ?? zone.identifier
        let detail = address?.regionName ?? zone.localizedName(for: .generic, locale: .current) ?? ""
        let coordinate = item.location.coordinate
        return Place(name: name, detail: detail, timeZoneIdentifier: zone.identifier,
                     latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}
