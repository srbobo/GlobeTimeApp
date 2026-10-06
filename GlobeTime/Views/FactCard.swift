import SwiftUI

/// Shows one fact with a topic badge, karaoke-style captions, and controls.
struct FactCard: View {
    let landing: Landing
    let entry: CatalogEntry
    let fact: Fact
    let session: GameSession

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                TopicBadge(topic: fact.topic)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(entry.name)
                        .font(Typography.title(16))
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityIdentifier("fact.place")
                    Text("Fact \(session.heardCount(for: entry)) of \(Place.expectedFactCount) heard")
                        .font(Typography.caption(11))
                        .foregroundStyle(Palette.inkSoft.color)
                        .accessibilityIdentifier("fact.progress")
                }
            }

            ScrollView(.vertical, showsIndicators: false) {
                CaptionText(text: fact.text, highlighted: session.spokenText == fact.text ? session.spokenRange : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 70, maxHeight: 170)

            HStack(spacing: 10) {
                Button {
                    session.repeatFact()
                } label: {
                    Label("Hear it again", systemImage: session.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.lavender.color, foreground: Palette.ink.color, compact: true))
                .accessibilityIdentifier("fact.repeat")

                Button {
                    session.anotherFact()
                } label: {
                    Label("Another fact", systemImage: "sparkles")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.coral.color, compact: true))
                .accessibilityIdentifier("fact.another")

                Spacer(minLength: 0)

                Button {
                    session.spinAgain()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 16, weight: .bold))
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.sky.color, foreground: Palette.ink.color, compact: true))
                .accessibilityLabel("Spin again")
                .accessibilityIdentifier("fact.spinAgain")
            }

            if landing.levels.count > 1 {
                Button {
                    session.backToLevels()
                } label: {
                    Label("Pick a different place", systemImage: "chevron.left")
                        .font(Typography.caption(14))
                        .foregroundStyle(Palette.inkSoft.color)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("fact.back")
            }
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel.fact")
    }
}

struct TopicBadge: View {
    let topic: FactTopic

    var body: some View {
        Label(topic.title, systemImage: topic.symbolName)
            .font(Typography.caption(13))
            .foregroundStyle(Palette.ink.color)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Palette.sunshine.color))
            .accessibilityIdentifier("fact.topic")
    }
}

/// Caption text whose spoken word is highlighted as the voice reads.
struct CaptionText: View {
    let text: String
    let highlighted: NSRange?

    var body: some View {
        segments
            .font(Typography.title(21))
            .lineSpacing(4)
            .multilineTextAlignment(.leading)
            .accessibilityIdentifier("fact.text")
            .accessibilityLabel(text)
    }

    private var segments: Text {
        CaptionHighlighter.segments(text: text, highlighting: highlighted).reduce(Text("")) { partial, segment in
            let piece = Text(segment.text)
            if segment.isHighlighted {
                return partial + piece.foregroundColor(Palette.coral.color).bold()
            }
            return partial + piece.foregroundColor(Palette.ink.color)
        }
    }
}
