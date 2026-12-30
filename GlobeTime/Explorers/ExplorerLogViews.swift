import SwiftUI

/// Three stars that fill in as a fact is seen: one star per showing, up to mastery.
struct StarRow: View {
    let filled: Int
    var total = ExplorerProgress.masteryViews
    var size: CGFloat = 22

    var body: some View {
        HStack(spacing: size * 0.18) {
            ForEach(0..<total, id: \.self) { index in
                Image(systemName: index < filled ? "star.fill" : "star")
                    .scaledFont(size: size, weight: .bold)
                    .foregroundStyle(index < filled ? Palette.sunshine.color : Palette.inkSoft.color)
                    // A yellow star alone barely shows on a cream card, so filled stars get a gold outline.
                    .overlay {
                        if index < filled {
                            Image(systemName: "star")
                                .scaledFont(size: size, weight: .bold)
                                .foregroundStyle(Palette.starGold.color)
                        }
                    }
                    .shadow(color: index < filled ? Palette.peach.color.opacity(0.8) : .clear, radius: 2, y: 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(min(filled, total)) of \(total) stars")
    }
}

/// Avatar, name, and streak flame in the top bar. Tapping opens the Explorer Log.
struct ExplorerChip: View {
    let profile: ExplorerProfile
    let streak: StreakSummary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ExplorerAvatarView(kind: profile.avatar)
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text(profile.name)
                        .appFont(.title, 16)
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(1)
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(streak.current > 0 ? Palette.coralDeep.color : Palette.inkSoft.color)
                        Text(verbatim: "\(streak.current)")
                            .foregroundStyle(Palette.inkSoft.color)
                    }
                    .appFont(.caption, 13)
                }
            }
            .padding(.leading, 4)
            .padding(.trailing, 14)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.white.opacity(0.75)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(profile.name), \(streak.current) day streak. Open explorer log.")
        .accessibilityIdentifier("explorer.chip")
    }
}

/// A cheerful banner when the day's first fact keeps the streak going.
struct StreakBanner: View {
    let message: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "flame.fill")
                .scaledFont(size: 22, weight: .bold)
                .foregroundStyle(Palette.coralDeep.color)
            Text(message)
                .appFont(.title, 16)
                .foregroundStyle(Palette.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(
            // A capsule around several lines of big text looks squashed, so it rounds less there.
            (dynamicTypeSize.isAccessibilitySize ? AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                                 : AnyShape(Capsule()))
                .fill(Palette.cream.color)
                .shadow(color: Palette.ink.color.opacity(0.15), radius: 10, y: 4)
        )
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("streak.banner")
    }
}

/// The explorer's achievements: streaks, days explored, facts mastered.
struct ExplorerLogSheet: View {
    let session: GameSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let progress = session.profiles.activeProgress
        let streak = session.streak
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    if let profile = session.profiles.activeProfile {
                        ExplorerAvatarView(kind: profile.avatar, pose: .exploring)
                            .frame(height: 170)
                        Text("\(profile.name)'s Explorer Log")
                            .appFont(.display, 26)
                            .foregroundStyle(Palette.ink.color)
                            .multilineTextAlignment(.center)
                    }
                    streakCard(streak)
                    // A plain Grid (not lazy) so every tile exists even when scrolled off a small sheet.
                    Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                        GridRow {
                            StatTile(value: streak.best, label: "Best streak", symbol: "trophy.fill", identifier: "log.best")
                            StatTile(value: streak.totalDays, label: "Days explored", symbol: "calendar", identifier: "log.days")
                        }
                        GridRow {
                            StatTile(value: progress.factsSeenCount, label: "Facts heard", symbol: "ear.fill", identifier: "log.heard")
                            StatTile(value: progress.masteredCount, label: "Facts mastered", symbol: "star.fill",
                                     identifier: "log.mastered")
                        }
                    }
                    Button {
                        dismiss()
                        session.switchExplorer()
                    } label: {
                        Label("Switch explorer", systemImage: "person.2.fill")
                    }
                    .buttonStyle(BubbleButtonStyle(fill: Palette.lavender.color, foreground: Palette.ink.color))
                    .accessibilityIdentifier("log.switch")
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(SkyBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("log.done")
                }
            }
        }
    }

    private func streakCard(_ streak: StreakSummary) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .scaledFont(size: 34, weight: .bold)
                    .foregroundStyle(Palette.coralDeep.color)
                Text("\(streak.current) days in a row")
                    .appFont(.display, 26)
                    .foregroundStyle(Palette.ink.color)
                    .accessibilityIdentifier("log.streak")
            }
            HStack(spacing: 6) {
                ForEach(session.recentDays(count: 7)) { day in
                    VStack(spacing: 4) {
                        Circle()
                            .fill(day.isActive ? Palette.coralDeep.color : Palette.inkSoft.color.opacity(0.15))
                            .overlay(Image(systemName: "checkmark").scaledFont(size: 13, weight: .heavy)
                                .foregroundStyle(.white).opacity(day.isActive ? 1 : 0))
                            .overlay(Circle().stroke(day.isToday ? Palette.ink.color : .clear, lineWidth: 2))
                            .frame(width: 30, height: 30)
                        Text(day.weekdayInitial)
                            .appFont(.caption, 12)
                            .foregroundStyle(Palette.inkSoft.color)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.isActive ? String(localized: "\(day.key): explored")
                                                     : String(localized: "\(day.key): not explored"))
                }
            }
            Text(streak.isActiveToday ? String(localized: "You explored today. See you tomorrow!")
                                      : String(localized: "Hear a fact today to keep your streak!"))
                .appFont(.body, 15)
                .foregroundStyle(Palette.inkSoft.color)
        }
        .frame(maxWidth: .infinity)
        .cardBackground()
    }
}

struct StatTile: View {
    let value: Int
    let label: LocalizedStringKey
    let symbol: String
    let identifier: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .scaledFont(size: 22, weight: .bold)
                .foregroundStyle(Palette.coralDeep.color)
            Text(verbatim: "\(value)")
                .appFont(.display, 28)
                .foregroundStyle(Palette.ink.color)
            Text(label)
                .appFont(.caption, 13)
                .foregroundStyle(Palette.inkSoft.color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.card.color))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}
