import SwiftUI

/// Layout 1 — stacked step cards: places, time, result, details.
struct CardsLayout: View {
    var body: some View {
        ScrollView {
            GlassEffectContainer(spacing: 16) {
                VStack(spacing: 16) {
                    StepCard(number: 1, title: "Where") {
                        VStack(spacing: 10) {
                            PlaceButton(role: .origin)
                            SwapPlacesButton()
                            PlaceButton(role: .destination)
                            ExtraPlacesRow()
                        }
                    }

                    StepCard(number: 2, title: "When") {
                        VStack(alignment: .leading, spacing: 12) {
                            MeetingTimePicker()
                            DurationPicker()
                                .pickerStyle(.segmented)
                        }
                    }

                    StepCard(number: 3, title: "Their time") {
                        VStack(alignment: .leading, spacing: 16) {
                            ConvertedTimeView()
                            SuggestedTimesView()
                        }
                    }

                    StepCard(number: 4, title: "Schedule") {
                        VStack(spacing: 12) {
                            MeetingDetailsFields()
                            ScheduleButton()
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }
}

struct StepCard<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Text("\(number)")
                    .font(.caption.bold())
                    .frame(width: 24, height: 24)
                    .background(.orange, in: .circle)
                Text(title)
                    .font(.title3.bold())
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}
