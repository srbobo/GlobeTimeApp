import SwiftUI

/// Full-screen quiz: questions from mastered facts, or a gentle "keep exploring" screen.
struct QuizView: View {
    let quiz: QuizSession
    let session: GameSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    content
                        .padding(20)
                        .frame(maxWidth: 640)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .onAppear { quiz.start() }
        .onDisappear { session.stopSpeaking() }
    }

    private var topBar: some View {
        HStack {
            Label("Quiz Time", systemImage: "star.circle.fill")
                .appFont(.display, 24)
                .foregroundStyle(Palette.ink.color)
            Spacer()
            if quiz.state != .locked && quiz.state != .finished {
                Text("\(quiz.index + 1) of \(quiz.total)")
                    .appFont(.title, 16)
                    .foregroundStyle(Palette.inkSoft.color)
                    .accessibilityIdentifier("quiz.counter")
            }
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .scaledFont(size: 16, weight: .heavy)
                    .foregroundStyle(Palette.inkSoft.color)
                    .padding(10)
                    .background(Circle().fill(Color.white.opacity(0.75)))
            }
            .accessibilityLabel("Close quiz")
            .accessibilityIdentifier("quiz.close")
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    @ViewBuilder
    private var content: some View {
        switch quiz.state {
        case .locked:
            QuizLockedView(session: session) { dismiss() }
        case .finished:
            finishedView
        case .asking, .answered:
            if let question = quiz.current {
                questionView(question)
            }
        }
    }

    private func questionView(_ question: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                TopicBadge(topic: question.fact.topic)
                Spacer()
                Button {
                    quiz.repeatQuestion()
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .scaledFont(size: 18, weight: .bold)
                }
                .buttonStyle(BubbleButtonStyle(fill: Palette.lavender.color, foreground: Palette.ink.color, compact: true))
                .accessibilityLabel("Hear it again")
                .accessibilityIdentifier("quiz.repeat")
            }
            Text(question.prompt)
                .appFont(.display, 24)
                .foregroundStyle(Palette.ink.color)
                .accessibilityIdentifier("quiz.prompt")
            Text(revealed ? question.text : question.masked.display)
                .appFont(.title, question.readingLevel.captionSize - 1)
                .foregroundStyle(Palette.ink.color)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("quiz.fact")
            VStack(spacing: 12) {
                ForEach(question.choices) { choice in
                    choiceButton(choice, answerId: question.answer.id)
                }
            }
            if case .answered(_, let correct) = quiz.state {
                feedback(correct: correct, answer: question.answer)
            }
        }
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quiz.question")
    }

    private var revealed: Bool {
        if case .answered = quiz.state { return true }
        return false
    }

    private func choiceButton(_ choice: CatalogEntry, answerId: String) -> some View {
        let style = choiceStyle(choice, answerId: answerId)
        return Button {
            quiz.answer(choice)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: style.symbol ?? choice.level.symbolName)
                    .scaledFont(size: 20, weight: .bold)
                    .frame(width: 28)
                Text(choice.name)
                    .appFont(.title, 19)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Palette.ink.color)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(style.fill))
            .opacity(style.dimmed ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(revealed)
        .accessibilityLabel(choice.name)
        .accessibilityIdentifier("quiz.choice.\(choice.id)")
    }

    private func choiceStyle(_ choice: CatalogEntry, answerId: String) -> (fill: Color, symbol: String?, dimmed: Bool) {
        guard case .answered(let picked, _) = quiz.state else {
            return (Palette.chipColor(for: choice.level).color, nil, false)
        }
        if choice.id == answerId { return (Palette.mint.color, "checkmark.circle.fill", false) }
        if choice.id == picked { return (Palette.coral.color.opacity(0.45), "xmark.circle.fill", false) }
        return (Palette.chipColor(for: choice.level).color, nil, true)
    }

    private func feedback(correct: Bool, answer: CatalogEntry) -> some View {
        VStack(spacing: 14) {
            Text(QuizSession.reveal(correct: correct, answer: answer))
                .appFont(.display, 22)
                .foregroundStyle(correct ? Palette.ink.color : Palette.inkSoft.color)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("quiz.feedback")
            Button {
                quiz.next()
            } label: {
                Label {
                    Text(quiz.isLastQuestion ? String(localized: "See my score") : String(localized: "Next question"))
                } icon: {
                    // The arrow points toward what comes next, which is leftward when the text reads right to left.
                    Image(systemName: "arrow.right.circle.fill")
                        .flipsForRightToLeftLayoutDirection(true)
                }
            }
            .buttonStyle(BubbleButtonStyle())
            .accessibilityIdentifier("quiz.next")
        }
        .frame(maxWidth: .infinity)
    }

    private var finishedView: some View {
        VStack(spacing: 18) {
            if let profile = session.profiles.activeProfile {
                ExplorerAvatarView(kind: profile.avatar, pose: .exploring)
                    .frame(height: 200)
            }
            StarRow(filled: quiz.stars, size: 40)
                .accessibilityIdentifier("quiz.stars")
            Text("\(quiz.score) out of \(quiz.total)")
                .appFont(.display, 34)
                .foregroundStyle(Palette.ink.color)
                .accessibilityIdentifier("quiz.score")
            Text(quiz.finishMessage)
                .appFont(.body, 18)
                .foregroundStyle(Palette.inkSoft.color)
                .multilineTextAlignment(.center)
            Button {
                dismiss()
            } label: {
                Label("Back to the globe", systemImage: "globe.americas.fill")
            }
            .buttonStyle(BubbleButtonStyle())
            .accessibilityIdentifier("quiz.done")
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quiz.finished")
    }
}

/// Shown when no fact has been heard three times yet.
struct QuizLockedView: View {
    let session: GameSession
    let backToGlobe: () -> Void

    var body: some View {
        let progress = session.profiles.activeProgress
        let almost = progress.factsInProgress.filter { progress.views(of: $0) == ExplorerProgress.masteryViews - 1 }.count
        VStack(spacing: 18) {
            if let profile = session.profiles.activeProfile {
                ExplorerAvatarView(kind: profile.avatar, pose: .exploring)
                    .frame(height: 230)
                    .accessibilityIdentifier("quiz.locked.avatar")
            }
            Text("Keep exploring, \(session.explorerName)!")
                .appFont(.display, 28)
                .foregroundStyle(Palette.ink.color)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("quiz.locked.title")
            Text("Quiz questions unlock when you hear a fact three times. Spin the globe to collect more stars!")
                .appFont(.body, 18)
                .foregroundStyle(Palette.inkSoft.color)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                StarRow(filled: 3, size: 20)
                Text("= quiz ready")
                    .appFont(.title, 16)
                    .foregroundStyle(Palette.inkSoft.color)
            }
            if almost > 0 {
                Text(String(localized: "\(almost) facts have 2 stars. Hear them once more!"))
                    .appFont(.title, 16)
                    .foregroundStyle(Palette.coralDeep.color)
                    .multilineTextAlignment(.center)
            }
            Button(action: backToGlobe) {
                Label("Back to the globe", systemImage: "globe.americas.fill")
            }
            .buttonStyle(BubbleButtonStyle())
            .accessibilityIdentifier("quiz.locked.back")
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quiz.locked")
    }
}
