import SwiftUI

/// Root view: the globe backdrop with the welcome screen, layout gallery, or planner on top.
struct ContentView: View {
    @AppStorage("globeMeet.hasSeenWelcome") private var hasSeenWelcome = false
    @AppStorage("globeMeet.layout") private var layout: AppLayout = .cards

    @State private var planner = MeetingPlanner()
    @State private var stage: Stage = UserDefaults.standard.bool(forKey: "globeMeet.hasSeenWelcome") ? .planner : .welcome
    @State private var showsLayoutGallery = false
    @State private var showsReminders = false
    @Environment(MeetingReminderService.self) private var reminders

    private enum Stage {
        case welcome, chooseLayout, planner
    }

    var body: some View {
        ZStack {
            GlobeBackground(places: stage == .planner ? [planner.origin, planner.destination] : [],
                            focus: stage == .planner ? planner.destination : nil)

            switch stage {
            case .welcome:
                WelcomeView {
                    withAnimation(.smooth) { stage = .chooseLayout }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            case .chooseLayout:
                LayoutGallery(selection: $layout) {
                    hasSeenWelcome = true
                    withAnimation(.smooth) { stage = .planner }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            case .planner:
                plannerScreen
                    .transition(.opacity)
            }
        }
        .environment(planner)
        .preferredColorScheme(.dark)
    }

    private var plannerScreen: some View {
        NavigationStack {
            layout.view
                .id(layout)
                .transition(.blurReplace)
                .navigationTitle("Globe Meet")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Picker("Layout", selection: $layout.animation(.smooth)) {
                                ForEach(AppLayout.allCases) { option in
                                    Label(option.name, systemImage: option.symbol).tag(option)
                                }
                            }
                            Divider()
                            Button("Show All Layouts", systemImage: "square.grid.2x2") {
                                showsLayoutGallery = true
                            }
                        } label: {
                            Label("Layout", systemImage: layout.symbol)
                        }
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
                            withAnimation(.snappy) { planner.meetingDate = MeetingPlanner.nextRoundHour() }
                        }
                    }
                }
                #if !os(macOS)
                .containerBackground(.clear, for: .navigation)
                #endif
        }
        .sheet(isPresented: $showsLayoutGallery) {
            LayoutGallery(selection: $layout) {
                showsLayoutGallery = false
            }
            .presentationBackground(.ultraThinMaterial)
            #if os(macOS)
            .frame(minWidth: 560, minHeight: 600)
            #endif
        }
        .sheet(isPresented: $showsReminders) {
            MeetingRemindersView()
        }
    }
}

#Preview {
    ContentView()
        .environment(MeetingReminderService.shared)
}
