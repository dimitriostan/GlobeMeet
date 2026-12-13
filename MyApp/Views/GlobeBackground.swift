import SwiftUI
import MapKit

/// A place pinned on the globe, drawn in its color.
struct GlobePin: Identifiable {
    let place: Place
    let tint: Color
    var id: String { place.id }
}

/// A slowly rotating satellite globe used as the app's backdrop.
/// When pins are given, the globe shows them with a dashed line from the first pin to each of the others,
/// and turns to show the focused place.
/// The person can drag, zoom, and tilt it wherever it shows through; the automatic rotation pauses while
/// they do and resumes from where they left it. While exploring, the globe is brighter and doesn't rotate.
struct GlobeBackground: View {
    var pins: [GlobePin] = []
    var focus: Place?
    var isExploring = false

    @State private var position: MapCameraPosition = .camera(
        MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 20, longitude: -100), distance: 28_000_000)
    )
    @State private var longitude: Double = -100
    @State private var latitude: Double = 20
    @State private var distance: Double = 28_000_000
    /// When the person last moved the globe; the automatic rotation waits until they've let go for a while.
    @State private var lastMovedByUser: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let secondsIdleBeforeResuming: TimeInterval = 15

    var body: some View {
        Map(position: $position, interactionModes: .all) {
            if let hub = pins.first {
                ForEach(pins.dropFirst()) { pin in
                    MapPolyline(coordinates: [hub.place.coordinate, pin.place.coordinate], contourStyle: .geodesic)
                        .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                }
            }
            ForEach(pins) { pin in
                Annotation(pin.place.name, coordinate: pin.place.coordinate) {
                    Circle()
                        .fill(pin.tint)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .shadow(color: pin.tint.opacity(0.8), radius: 8)
                }
            }
        }
        .mapStyle(.imagery(elevation: .realistic))
        .mapControlVisibility(.hidden)
        .onMapCameraChange(frequency: .continuous) { context in
            // Programmatic moves (the rotation) aren't "positioned by user", so only real drags count.
            guard position.positionedByUser else { return }
            lastMovedByUser = .now
            longitude = context.camera.centerCoordinate.longitude
            latitude = context.camera.centerCoordinate.latitude
            distance = context.camera.distance
        }
        .overlay {
            // Darkens the globe so glass cards and text stay readable; lighter while exploring.
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.15), .black.opacity(0.6)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(isExploring ? 0.4 : 1)
                .allowsHitTesting(false)
        }
        .background(Color.black)
        .ignoresSafeArea()
        .animation(.smooth, value: isExploring)
        .task(id: AnimationKey(focusID: focus?.id, isExploring: isExploring)) {
            await animateGlobe()
        }
        .accessibilityHidden(!isExploring)
    }

    private struct AnimationKey: Equatable {
        let focusID: String?
        let isExploring: Bool
    }

    private func animateGlobe() async {
        // While exploring, leave the camera wherever the person puts it.
        guard !isExploring else { return }
        if let focus {
            // Fly to the focused place first.
            longitude = focus.longitude
            latitude = focus.latitude * 0.6
            distance = 24_000_000
            withAnimation(.easeInOut(duration: 2.5)) {
                position = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
                                             distance: distance))
            }
            try? await Task.sleep(for: .seconds(6))
        }
        guard !reduceMotion else { return }
        // Then keep the earth turning gently, pausing while the person is moving it.
        while !Task.isCancelled {
            if let lastMovedByUser, Date.now.timeIntervalSince(lastMovedByUser) < Self.secondsIdleBeforeResuming {
                try? await Task.sleep(for: .seconds(1))
                continue
            }
            longitude += 20
            if longitude > 180 { longitude -= 360 }
            withAnimation(.linear(duration: 8)) {
                position = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
                                             distance: distance))
            }
            try? await Task.sleep(for: .seconds(8))
        }
    }
}

#Preview {
    GlobeBackground(pins: [GlobePin(place: .newYork, tint: PlaceRole.origin.tint),
                           GlobePin(place: .shanghai, tint: PlaceRole.destination.tint),
                           GlobePin(place: Place.popular[16], tint: PlaceRole.extraTint(at: 0))],
                    focus: .shanghai)
}
