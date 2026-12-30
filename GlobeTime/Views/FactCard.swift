import SwiftUI

/// Shows the spin's one fact with a topic badge, star progress, karaoke-style captions, reading level, and controls.
struct FactCard: View {
    let entry: CatalogEntry
    let fact: Fact
    let index: Int
    let session: GameSession
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let views = session.views(of: entry, index: index)
        let level = session.readingLevel
        let text = fact.text(at: level)
        let largeText = dynamicTypeSize.isAccessibilitySize
        // Rows sit side by side normally and stack at the largest text sizes, so nothing runs off the card.
        let rowLayout = largeText
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        VStack(alignment: .leading, spacing: 14) {
            rowLayout {
                TopicBadge(topic: fact.topic)
                if !largeText { Spacer() }
                Text(entry.name)
                    .appFont(.title, 16)
                    .foregroundStyle(Palette.ink.color)
                    .lineLimit(largeText ? nil : 1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("fact.place")
            }

            // The whole fact shows without scrolling, since new readers would not know to scroll. It only
            // scrolls when the card has no room, as in an iPhone's landscape layout.
            let caption = CaptionText(text: text, highlighted: session.spokenText == text ? session.spokenRange : nil,
                                      size: level.captionSize)
                .frame(maxWidth: .infinity, alignment: .leading)
            ViewThatFits(in: .vertical) {
                caption.fixedSize(horizontal: false, vertical: true)
                ScrollView(.vertical, showsIndicators: false) { caption }
            }

            ReadingLevelControl(level: level, onEasier: session.readEasier, onHarder: session.readHarder)

            masteryRow(views: views)

            rowLayout {
                Button {
                    session.repeatFact()
                } label: {
                    Label("Hear it again", systemImage: session.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.lavender.color, foreground: Palette.ink.color, compact: true))
                .accessibilityIdentifier("fact.repeat")

                if !largeText { Spacer(minLength: 0) }

                Button {
                    session.spinAgain()
                } label: {
                    Label("Spin again", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.coralDeep.color, compact: true))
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
        let largeText = dynamicTypeSize.isAccessibilitySize
        let layout = largeText
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            StarRow(filled: views)
                .accessibilityIdentifier("fact.stars")
            Text(masteryMessage(views: views))
                .appFont(.caption, 14)
                .foregroundStyle(views >= ExplorerProgress.masteryViews ? Palette.coralDeep.color : Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("fact.mastery")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: largeText ? .infinity : nil, alignment: .leading)
        .background(CreamPill(largeText: largeText))
    }

    private func masteryMessage(views: Int) -> String {
        switch views {
        case ..<1: return String(localized: "New fact!")
        case 1: return String(localized: "Seen 1 time. 2 more for the quiz!")
        case ExplorerProgress.masteryViews - 1: return String(localized: "Seen 2 times. 1 more for the quiz!")
        case ExplorerProgress.masteryViews: return String(localized: "Quiz unlocked!")
        default: return String(localized: "Mastered! Seen \(views) times.")
        }
    }
}

struct TopicBadge: View {
    let topic: FactTopic

    var body: some View {
        Label(topic.title, systemImage: topic.symbolName)
            .appFont(.caption, 13)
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
    var size: CGFloat = ReadingLevel.storyteller.captionSize

    var body: some View {
        segments
            .appFont(.title, size)
            .lineSpacing(4)
            .multilineTextAlignment(.leading)
            .accessibilityIdentifier("fact.text")
            .accessibilityLabel(text)
    }

    private var segments: Text {
        CaptionHighlighter.segments(text: text, highlighting: highlighted).reduce(Text("")) { partial, segment in
            let piece = Text(segment.text)
            if segment.isHighlighted {
                return partial + piece.foregroundColor(Palette.coralDeep.color).bold()
            }
            return partial + piece.foregroundColor(Palette.ink.color)
        }
    }
}

/// "Easier" and "Harder" buttons around one book per reading level, filled up to the explorer's level.
struct ReadingLevelControl: View {
    let level: ReadingLevel
    let onEasier: () -> Void
    let onHarder: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Narrow screens (iPhone Duo's outer screen) can't fit both buttons with their icons and used to
        // squeeze the words into "Easie / r". There the row drops the icons instead, and at the largest
        // text sizes the books and buttons stack.
        ViewThatFits(in: .horizontal) {
            row(showIcons: true)
            row(showIcons: false)
            column
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(CreamPill(largeText: dynamicTypeSize.isAccessibilitySize))
    }

    private func row(showIcons: Bool) -> some View {
        HStack(spacing: 8) {
            easierButton(showIcon: showIcons)
            Spacer(minLength: 0)
            books
            Spacer(minLength: 0)
            harderButton(showIcon: showIcons)
        }
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 8) {
            books
                .padding(.horizontal, 10)
            easierButton(showIcon: true)
            harderButton(showIcon: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var books: some View {
        HStack(spacing: 4) {
            ForEach(ReadingLevel.allCases) { step in
                Image(systemName: step <= level ? "book.fill" : "book")
                    .scaledFont(size: 15, weight: .bold)
                    .foregroundStyle(step <= level ? Palette.coralDeep.color : Palette.inkSoft.color)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading level \(level.number) of \(ReadingLevel.allCases.count), \(level.title)")
        .accessibilityIdentifier("fact.readingLevel")
    }

    private func easierButton(showIcon: Bool) -> some View {
        stepButton("Easier", accessibility: "Easier words", symbol: "minus.circle.fill", showIcon: showIcon,
                   enabled: level.easier != nil, action: onEasier)
            .accessibilityIdentifier("fact.easier")
    }

    private func harderButton(showIcon: Bool) -> some View {
        stepButton("Harder", accessibility: "Harder words", symbol: "plus.circle.fill", showIcon: showIcon,
                   enabled: level.harder != nil, action: onHarder)
            .accessibilityIdentifier("fact.harder")
    }

    private func stepButton(_ title: LocalizedStringKey, accessibility: LocalizedStringKey, symbol: String, showIcon: Bool,
                            enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(AdaptiveLabelStyle(showsIcon: showIcon))
                .appFont(.caption, 14)
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(enabled ? Palette.ink.color : Palette.inkSoft.color.opacity(0.4))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(enabled ? Palette.mint.color : Color.clear))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(accessibility)
    }
}

/// The cream backdrop behind the fact card's rows: a capsule, or a rounded box around the
/// several lines those rows take at the largest text sizes.
private struct CreamPill: View {
    let largeText: Bool

    var body: some View {
        if largeText {
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.cream.color)
        } else {
            Capsule().fill(Palette.cream.color)
        }
    }
}
