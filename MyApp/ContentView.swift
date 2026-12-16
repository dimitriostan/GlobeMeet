import SwiftUI

/// Root view: the globe backdrop with the welcome screen or the planner on top.
/// (The other layouts and the layout gallery are archived in `Archive/Layouts`.)
struct ContentView: View {
    @AppStorage("globeMeet.hasSeenWelcome") private var hasSeenWelcome = false

    @Environment(MeetingPlanner.self) private var planner
    @State private var stage: Stage = UserDefaults.standard.bool(forKey: "globeMeet.hasSeenWelcome") ? .planner : .welcome
    @State private var showsReminders = false
    @State private var isExploringGlobe = false
    @Environment(MeetingReminderService.self) private var reminders

    private enum Stage {
        case welcome, planner
    }

    var body: some View {
        ZStack {
            GlobeBackground(pins: stage == .planner ? globePins : [],
                            focus: stage == .planner ? planner.destination : nil,
                            isExploring: isExploringGlobe)

            switch stage {
            case .welcome:
                WelcomeView {
                    hasSeenWelcome = true
                    withAnimation(.smooth) { stage = .planner }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            case .planner:
                // The planner covers the whole window, so it steps aside while the globe is being explored.
                if isExploringGlobe {
                    exploreControls
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    plannerScreen
                        .transition(.opacity)
                }
            }
        }
        .environment(planner)
        .preferredColorScheme(.dark)
        .task { await planner.followCurrentTime() }
    }

    /// Your place, the other place, then each extra place in its own color.
    private var globePins: [GlobePin] {
        [GlobePin(place: planner.origin, tint: PlaceRole.origin.tint),
         GlobePin(place: planner.destination, tint: PlaceRole.destination.tint)]
        + planner.extraPlaces.enumerated().map { index, place in
            GlobePin(place: place, tint: PlaceRole.extraTint(at: index))
        }
    }

    private var plannerScreen: some View {
        plannerContent
            .sheet(isPresented: $showsReminders) {
                MeetingRemindersView()
            }
    }

    #if os(iOS)
    /// On iPhone a navigation bar covers the whole screen and swallows drags meant for the globe,
    /// so the planner gets a slim row of small buttons instead and the globe stays touchable around it.
    private var plannerContent: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                smallButton("Now", systemImage: "clock.arrow.circlepath") {
                    withAnimation(.snappy) { planner.goLive() }
                }
                Spacer()
                smallButton("Explore Globe", systemImage: "globe.europe.africa.fill") {
                    withAnimation(.smooth) { isExploringGlobe = true }
                }
                smallButton("Meeting Reminders",
                            systemImage: reminders.isWorking ? "bell.badge.fill" : "bell.slash") {
                    showsReminders = true
                }
            }
            .overlay {
                Text("Globe Meet")
                    .font(.subheadline.weight(.semibold))
                    .allowsHitTesting(false)
            }
            .padding(.horizontal)
            FocusLayout()
        }
    }

    private func smallButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.caption2.weight(.semibold))
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.mini)
    }
    #else
    private var plannerContent: some View {
        NavigationStack {
            FocusLayout()
                .navigationTitle("Globe Meet")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Explore Globe", systemImage: "globe.europe.africa.fill") {
                            withAnimation(.smooth) { isExploringGlobe = true }
                        }
                        .help("Hide the planner and spin, tilt, and zoom the globe")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Meeting Reminders",
                               systemImage: reminders.isWorking ? "bell.badge.fill" : "bell.slash") {
                            showsReminders = true
                        }
                        .help("Get notified before every meeting on your calendar")
                    }
                    ToolbarItem(placement: .navigation) {
                        Button("Now", systemImage: "clock.arrow.circlepath") {
                            withAnimation(.snappy) { planner.goLive() }
                        }
                        .help("Show the live current time")
                    }
                }
                #if !os(macOS)
                .containerBackground(.clear, for: .navigation)
                #endif
        }
    }
    #endif

    /// Shown instead of the planner while exploring: a hint and a way back.
    private var exploreControls: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("Drag to spin · Scroll or pinch to zoom · Two fingers to tilt")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .glassEffect(.regular, in: .capsule)
                .allowsHitTesting(false)
            Button {
                withAnimation(.smooth) { isExploringGlobe = false }
            } label: {
                Label("Back to Planner", systemImage: "chevron.down")
                    .font(.headline)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .keyboardShortcut(.cancelAction)
        }
        .padding(.bottom, 32)
    }
}

#Preview {
    ContentView()
        .environment(MeetingReminderService.shared)
        .environment(MeetingPlanner())
}
