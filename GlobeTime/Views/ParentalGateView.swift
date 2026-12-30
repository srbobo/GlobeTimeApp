import SwiftUI

/// The sheet behind the gear button: a grown-ups-only question first, then Settings.
struct GrownUpsSheet: View {
    let model: AppModel
    let session: GameSession
    @State private var unlocked = false

    var body: some View {
        if unlocked {
            SettingsSheet(model: model, session: session)
        } else {
            ParentalGateView { withAnimation { unlocked = true } }
        }
    }
}

/// Asks a times-table question in words and takes the answer on a big number pad.
struct ParentalGateView: View {
    let onPass: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var challenge = ParentalGateChallenge.random()
    @State private var entry = ""
    @State private var missed = false

    private let maxDigits = 2
    private let columns = Array(repeating: GridItem(.fixed(84), spacing: 14), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Image(systemName: "lock.fill")
                        .scaledFont(size: 34, weight: .bold)
                        .foregroundStyle(Palette.lavender.color)
                    Text("Grown-ups only")
                        .appFont(.display, 28)
                        .foregroundStyle(Palette.ink.color)
                    Text(challenge.question)
                        .appFont(.title, 22)
                        .foregroundStyle(Palette.ink.color)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("parentalGate.question")
                    entryField
                    Text(missed ? "Not quite. Here's a new one." : "Type the answer to open Settings.")
                        .appFont(.body, 15)
                        .foregroundStyle(missed ? Palette.coralDeep.color : Palette.inkSoft.color)
                        .accessibilityIdentifier("parentalGate.hint")
                    keypad
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .background(LinearGradient(colors: [Palette.skyTop.color, Palette.skyBottom.color],
                                       startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("parentalGate.cancel")
                }
            }
        }
    }

    private var entryField: some View {
        Text(entry.isEmpty ? " " : entry)
            .appFont(.display, 40)
            .foregroundStyle(Palette.ink.color)
            .frame(width: 140, height: 64)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.85)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Answer")
            .accessibilityValue(entry)
            .accessibilityIdentifier("parentalGate.entry")
    }

    private var keypad: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(1...9, id: \.self) { digit in key(digit) }
            Color.clear.frame(height: 64)
            key(0)
            Button { if !entry.isEmpty { entry.removeLast() } } label: {
                Image(systemName: "delete.left.fill").frame(width: 84, height: 64)
            }
            .buttonStyle(KeypadButtonStyle(fill: Palette.peach.color))
            .accessibilityLabel("Delete")
            .accessibilityIdentifier("parentalGate.delete")
        }
    }

    private func key(_ digit: Int) -> some View {
        Button { type(digit) } label: {
            Text(verbatim: "\(digit)").frame(width: 84, height: 64)
        }
        .buttonStyle(KeypadButtonStyle(fill: Palette.sky.color))
        .accessibilityIdentifier("parentalGate.key.\(digit)")
    }

    private func type(_ digit: Int) {
        guard entry.count < maxDigits else { return }
        entry.append(String(digit))
        guard entry.count == String(challenge.answer).count else { return }
        if challenge.accepts(entry) {
            onPass()
        } else {
            var generator = SystemRandomNumberGenerator()
            challenge = ParentalGateChallenge.next(after: challenge, using: &generator)
            entry = ""
            missed = true
        }
    }
}

/// A chunky rounded key for the parental gate's number pad.
private struct KeypadButtonStyle: ButtonStyle {
    let fill: Color
    @Environment(\.reducesMotion) private var reducesMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .appFont(.display, 28)
            .foregroundStyle(Palette.ink.color)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(fill))
            .scaleEffect(Motion.pressedScale(0.92, isPressed: configuration.isPressed, reduced: reducesMotion))
            .opacity(configuration.isPressed && reducesMotion ? 0.75 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
