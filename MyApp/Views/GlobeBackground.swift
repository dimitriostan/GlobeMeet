import SwiftUI
import MapKit

/// A slowly rotating satellite globe used as the app's backdrop.
/// When places are given, the globe pins them and turns to show the pair.
/// When interactive, the person can spin, tilt, and zoom it and the automatic rotation stops.
struct GlobeBackground: View {
    var places: [Place] = []
    var focus: Place?
    var isInteractive = false

    @State private var position: MapCameraPosition = .camera(
        MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 20, longitude: -100), distance: 28_000_000)
    )
    @State private var longitude: Double = -100
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Map(position: $position, interactionModes: isInteractive ? .all : []) {
            ForEach(places) { place in
                Annotation(place.name, coordinate: place.coordinate) {
                    Circle()
                        .fill(place == focus ? Color.orange : Color.cyan)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .shadow(color: (place == focus ? Color.orange : Color.cyan).opacity(0.8), radius: 8)
                }
            }
            if places.count == 2 {
                MapPolyline(coordinates: places.map(\.coordinate), contourStyle: .geodesic)
                    .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
            }
        }
        .mapStyle(.imagery(elevation: .realistic))
        .mapControlVisibility(.hidden)
        .allowsHitTesting(isInteractive)
        .overlay {
            // Darkens the globe so glass cards and text stay readable; lighter while exploring.
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.15), .black.opacity(0.6)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(isInteractive ? 0.4 : 1)
                .allowsHitTesting(false)
        }
        .background(Color.black)
        .ignoresSafeArea()
        .animation(.smooth, value: isInteractive)
        .task(id: AnimationKey(focusID: focus?.id, isInteractive: isInteractive)) {
            await animateGlobe()
        }
        .accessibilityHidden(!isInteractive)
    }

    private struct AnimationKey: Equatable {
        let focusID: String?
        let isInteractive: Bool
    }

    private func animateGlobe() async {
        // While exploring, leave the camera wherever the person puts it.
        guard !isInteractive else { return }
        if let focus {
            // Fly to the focused place first.
            longitude = focus.longitude
            withAnimation(.easeInOut(duration: 2.5)) {
                position = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: focus.latitude * 0.6, longitude: longitude),
                                             distance: 24_000_000))
            }
            try? await Task.sleep(for: .seconds(6))
        }
        guard !reduceMotion else { return }
        // Then keep the earth turning gently.
        while !Task.isCancelled {
            longitude += 20
            if longitude > 180 { longitude -= 360 }
            withAnimation(.linear(duration: 8)) {
                position = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 20, longitude: longitude),
                                             distance: 28_000_000))
            }
            try? await Task.sleep(for: .seconds(8))
        }
    }
}

#Preview {
    GlobeBackground(places: [.newYork, .shanghai], focus: .shanghai)
}
