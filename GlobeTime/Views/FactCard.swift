import SwiftUI

/// Shows the spin's one fact with a topic badge, star progress, karaoke-style captions, and controls.
struct FactCard: View {
    let entry: CatalogEntry
    let fact: Fact
    let index: Int
    let session: GameSession

    var body: some View {
        let views = session.views(of: entry, index: index)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                TopicBadge(topic: fact.topic)
                Spacer()
                Text(entry.name)
                    .font(Typography.title(16))
                    .foregroundStyle(Palette.ink.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("fact.place")
            }

            ScrollView(.vertical, showsIndicators: false) {
                CaptionText(text: fact.text, highlighted: session.spokenText == fact.text ? session.spokenRange : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 70, maxHeight: 170)

            masteryRow(views: views)

            HStack(spacing: 10) {
                Button {
                    session.repeatFact()
                } label: {
                    Label("Hear it again", systemImage: session.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.lavender.color, foreground: Palette.ink.color, compact: true))
                .accessibilityIdentifier("fact.repeat")

                Spacer(minLength: 0)

                Button {
                    session.spinAgain()
                } label: {
                    Label("Spin again", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.coral.color, compact: true))
                .accessibilityIdentifier("fact.spinAgain")
            }
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel.fact")
    }

    /// One star per time this explorer has seen the fact; three stars unlock it for the quiz.
    private func masteryRow(views: Int) -> some View {
        HStack(spacing: 10) {
            StarRow(filled: views)
                .accessibilityIdentifier("fact.stars")
            Text(masteryMessage(views: views))
                .font(Typography.caption(14))
                .foregroundStyle(views >= ExplorerProgress.masteryViews ? Palette.coral.color : Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("fact.mastery")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(Palette.cream.color))
    }

    private func masteryMessage(views: Int) -> String {
        switch views {
        case ..<1: return "New fact!"
        case 1: return "Seen 1 time. 2 more for the quiz!"
        case ExplorerProgress.masteryViews - 1: return "Seen 2 times. 1 more for the quiz!"
        case ExplorerProgress.masteryViews: return "Quiz unlocked!"
        default: return "Mastered! Seen \(views) times."
        }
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
