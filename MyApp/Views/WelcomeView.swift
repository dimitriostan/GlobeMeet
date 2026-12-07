import SwiftUI

/// First-launch welcome screen over the spinning globe.
struct WelcomeView: View {
    var onContinue: () -> Void

    @State private var appeared = false

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 14) {
                Image(systemName: "globe.americas.fill")
                    .font(.system(size: 72))
                    .symbolEffect(.breathe, options: .repeating, isActive: appeared)
                    .foregroundStyle(.cyan, .white)
                    .padding(24)
                    .glassEffect(.regular, in: .circle)

                Text("Globe Meet")
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                Text("Plan meetings across the world without doing the math.")
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 20)

            GlassEffectContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    feature("mappin.and.ellipse", "Pick any two places", "Type a city like Shanghai or New York.")
                    feature("clock.arrow.2.circlepath", "See their date and time", "Next day? Middle of the night? You’ll know instantly.")
                    feature("calendar.badge.plus", "Add it to Calendar", "Opens Calendar pre-filled so you only add the rest.")
                }
                .padding(20)
                .glassEffect(.regular, in: .rect(cornerRadius: 28))
            }
            .frame(maxWidth: 520)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 30)

            Spacer()

            Button {
                onContinue()
            } label: {
                Label("Get Started", systemImage: "arrow.right")
                    .font(.headline)
                    .frame(maxWidth: 360)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(.orange)
            .opacity(appeared ? 1 : 0)
        }
        .padding(28)
        .foregroundStyle(.white)
        .onAppear {
            withAnimation(.smooth(duration: 1.2).delay(0.2)) { appeared = true }
        }
    }

    private func feature(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.orange)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }
}

#Preview {
    ZStack {
        GlobeBackground()
        WelcomeView {}
    }
}
