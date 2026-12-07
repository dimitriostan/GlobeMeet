import SwiftUI

/// The five layouts the person can choose between.
enum AppLayout: String, CaseIterable, Identifiable {
    case cards
    case split
    case dashboard
    case timeline
    case focus

    var id: String { rawValue }

    var name: String {
        switch self {
        case .cards: "Cards"
        case .split: "Side by Side"
        case .dashboard: "Dashboard"
        case .timeline: "Hour Strip"
        case .focus: "Focus"
        }
    }

    var summary: String {
        switch self {
        case .cards: "Step-by-step cards, top to bottom. Clear and simple."
        case .split: "Both cities next to each other with live clocks."
        case .dashboard: "Tiles with clocks, time difference and work-hour status."
        case .timeline: "Two 24-hour strips lined up. Tap an hour to pick it."
        case .focus: "One big sentence with the answer. Minimal and bold."
        }
    }

    var symbol: String {
        switch self {
        case .cards: "rectangle.stack.fill"
        case .split: "rectangle.split.2x1.fill"
        case .dashboard: "square.grid.2x2.fill"
        case .timeline: "chart.bar.xaxis"
        case .focus: "text.aligncenter"
        }
    }

    @ViewBuilder
    var view: some View {
        switch self {
        case .cards: CardsLayout()
        case .split: SplitLayout()
        case .dashboard: DashboardLayout()
        case .timeline: TimelineLayout()
        case .focus: FocusLayout()
        }
    }
}

/// A gallery for choosing a layout, with a small sketch of each one.
struct LayoutGallery: View {
    @Binding var selection: AppLayout
    var onDone: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Choose your layout")
                    .font(.largeTitle.bold())
                Text("You can change it any time from the toolbar.")
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(AppLayout.allCases) { layout in
                        Button {
                            withAnimation(.snappy) { selection = layout }
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                LayoutSketch(layout: layout)
                                    .frame(height: 90)
                                HStack {
                                    Image(systemName: layout.symbol)
                                    Text(layout.name).font(.headline)
                                    Spacer()
                                    if selection == layout {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.orange)
                                    }
                                }
                                Text(layout.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .contentShape(.rect(cornerRadius: 22))
                        }
                        .buttonStyle(.plain)
                        .glassEffect(selection == layout ? .regular.tint(.orange.opacity(0.35)).interactive() : .regular.interactive(),
                                     in: .rect(cornerRadius: 22))
                        .accessibilityAddTraits(selection == layout ? .isSelected : [])
                    }
                }

                Button {
                    onDone()
                } label: {
                    Text("Use \(selection.name)")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(.orange)
            }
            .padding(24)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(.white)
        .scrollContentBackground(.hidden)
    }
}

/// Tiny wireframe that hints at what each layout looks like.
struct LayoutSketch: View {
    let layout: AppLayout

    var body: some View {
        let block = RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.35))
        let accent = RoundedRectangle(cornerRadius: 5).fill(.orange.opacity(0.8))
        Group {
            switch layout {
            case .cards:
                VStack(spacing: 5) { block; block; accent.frame(height: 14) }
            case .split:
                VStack(spacing: 5) {
                    HStack(spacing: 5) { block; block }
                    accent.frame(height: 14)
                }
            case .dashboard:
                VStack(spacing: 5) {
                    HStack(spacing: 5) { block; block }
                    HStack(spacing: 5) { block; block; block }
                    accent.frame(height: 10)
                }
            case .timeline:
                VStack(spacing: 4) {
                    block.frame(height: 14)
                    HStack(spacing: 2) {
                        ForEach(0..<12, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(index == 6 ? Color.orange : (3...8).contains(index) ? .green.opacity(0.7) : .indigo.opacity(0.6))
                        }
                    }
                    HStack(spacing: 2) {
                        ForEach(0..<12, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(index == 6 ? Color.orange : (0...2).contains(index) || index > 9 ? .green.opacity(0.7) : .indigo.opacity(0.6))
                        }
                    }
                    accent.frame(height: 10)
                }
            case .focus:
                VStack(spacing: 6) {
                    Spacer()
                    block.frame(width: 90, height: 10)
                    RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.7)).frame(width: 110, height: 22)
                    block.frame(width: 70, height: 10)
                    Spacer()
                    accent.frame(height: 12)
                }
            }
        }
        .padding(8)
        .background(.black.opacity(0.25), in: .rect(cornerRadius: 12))
        .accessibilityHidden(true)
    }
}
