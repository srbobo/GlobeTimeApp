import SwiftUI

/// Shown whenever nobody is signed in: create the first explorer, or pick who is playing.
struct ProfileGateView: View {
    let profiles: ProfileStore

    var body: some View {
        if profiles.profiles.isEmpty {
            ProfileEditorView(profiles: profiles, editing: nil, isFirstExplorer: true)
        } else {
            ProfilePickerView(profiles: profiles)
        }
    }
}

/// "Who's exploring tonight?" with a big card for each child.
struct ProfilePickerView: View {
    let profiles: ProfileStore
    @State private var addingExplorer = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 6) {
                    Text(verbatim: "Globe Time")
                        .appFont(.display, 40)
                        .foregroundStyle(Palette.ink.color)
                    Text("Who's exploring tonight?")
                        .appFont(.title, 22)
                        .foregroundStyle(Palette.inkSoft.color)
                        .accessibilityIdentifier("picker.title")
                }
                .padding(.top, 40)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 18)], spacing: 18) {
                    ForEach(profiles.profiles) { profile in
                        Button {
                            profiles.select(profile.id)
                        } label: {
                            ExplorerCard(name: profile.name, kind: profile.avatar,
                                         isHighlighted: profile.id == profiles.lastActiveProfileId)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play as \(profile.name)")
                        .accessibilityIdentifier("picker.explorer.\(profile.name)")
                    }
                    Button {
                        addingExplorer = true
                    } label: {
                        NewExplorerCard()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add a new explorer")
                    .accessibilityIdentifier("picker.add")
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: 720)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 32)
        }
        .sheet(isPresented: $addingExplorer) {
            ProfileEditorView(profiles: profiles, editing: nil, isFirstExplorer: false)
        }
    }
}

struct ExplorerCard: View {
    let name: String
    let kind: AvatarKind
    var isHighlighted = false

    var body: some View {
        VStack(spacing: 10) {
            ExplorerAvatarView(kind: kind)
                .frame(width: 120, height: 120)
            Text(name)
                .appFont(.title, 20)
                .foregroundStyle(Palette.ink.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Palette.card.color)
                .shadow(color: Palette.ink.color.opacity(isHighlighted ? 0.22 : 0.1), radius: isHighlighted ? 14 : 8, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(isHighlighted ? Palette.coralDeep.color : .clear, lineWidth: 3)
        )
    }
}

struct NewExplorerCard: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "plus")
                .scaledFont(size: 44, weight: .heavy)
                .foregroundStyle(Palette.coralDeep.color)
                .frame(width: 120, height: 120)
                .background(Circle().fill(Palette.cream.color))
            Text("New explorer")
                .appFont(.title, 20)
                .foregroundStyle(Palette.inkSoft.color)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Palette.coral.color.opacity(0.5), style: StrokeStyle(lineWidth: 2.5, dash: [8, 6]))
        )
    }
}

/// Create a new explorer or edit an existing one: a name, one of two avatars, and a reading level.
struct ProfileEditorView: View {
    let profiles: ProfileStore
    let editing: ExplorerProfile?
    var isFirstExplorer = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.reducesMotion) private var reducesMotion
    @State private var name = ""
    @State private var avatar: AvatarKind?
    @State private var readingLevel = ExplorerProfile.defaultReadingLevel
    @FocusState private var nameFocused: Bool

    private var canSave: Bool {
        ExplorerProfile.cleanedName(name) != nil && avatar != nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                header
                avatarChoices
                nameField
                ReadingLevelPicker(selection: $readingLevel)
                Button(action: save) {
                    Label(editing == nil ? String(localized: "Let's explore!") : String(localized: "Save"), systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: 320)
                }
                .buttonStyle(BubbleButtonStyle(fill: canSave ? Palette.coralDeep.color : Palette.inkSoft.color.opacity(0.35)))
                .disabled(!canSave)
                .accessibilityIdentifier("editor.save")
                if !isFirstExplorer {
                    Button("Cancel") { dismiss() }
                        .appFont(.body, 16)
                        .foregroundStyle(Palette.inkSoft.color)
                        .accessibilityIdentifier("editor.cancel")
                }
            }
            .padding(24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(SkyBackground())
        .onAppear {
            name = editing?.name ?? ""
            avatar = editing?.avatar
            readingLevel = editing?.readingLevel ?? ExplorerProfile.defaultReadingLevel
        }
    }

    private var headerTitle: String {
        if isFirstExplorer { return String(localized: "Welcome to Globe Time!") }
        return editing == nil ? String(localized: "New explorer") : String(localized: "Edit explorer")
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(headerTitle)
                .appFont(.display, 32)
                .foregroundStyle(Palette.ink.color)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("editor.title")
            Text("Pick your explorer and type your name.")
                .appFont(.body, 17)
                .foregroundStyle(Palette.inkSoft.color)
        }
        .padding(.top, 24)
    }

    private var avatarChoices: some View {
        HStack(spacing: 18) {
            ForEach(AvatarKind.allCases) { kind in
                Button {
                    avatar = kind
                } label: {
                    VStack(spacing: 8) {
                        ExplorerAvatarView(kind: kind)
                            .frame(width: 130, height: 130)
                        Text(kind.title)
                            .appFont(.title, 16)
                            .foregroundStyle(Palette.ink.color)
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Palette.card.color)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .stroke(avatar == kind ? Palette.coralDeep.color : .clear, lineWidth: 4)
                    )
                    .scaleEffect(avatar == kind && !reducesMotion ? 1.04 : 1)
                    .animation(Motion.animation(.spring(response: 0.3, dampingFraction: 0.6), reduced: reducesMotion),
                               value: avatar)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(kind.title)
                .accessibilityAddTraits(avatar == kind ? .isSelected : [])
                .accessibilityIdentifier("editor.avatar.\(kind.rawValue)")
            }
        }
    }

    private var nameField: some View {
        TextField("Your name", text: $name)
            .appFont(.title, 24)
            .foregroundStyle(Palette.ink.color)
            .multilineTextAlignment(.center)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($nameFocused)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .background(Capsule().fill(Palette.card.color))
            .overlay(Capsule().stroke(Palette.lavender.color, lineWidth: 2))
            .frame(maxWidth: 360)
            .onChange(of: name) { _, newValue in
                if newValue.count > ExplorerProfile.maxNameLength {
                    name = String(newValue.prefix(ExplorerProfile.maxNameLength))
                }
            }
            .onSubmit { if canSave { save() } }
            .accessibilityIdentifier("editor.name")
    }

    private func save() {
        guard let avatar else { return }
        if let editing {
            profiles.updateProfile(id: editing.id, name: name, avatar: avatar, readingLevel: readingLevel)
        } else {
            profiles.createProfile(name: name, avatar: avatar, readingLevel: readingLevel)
        }
        dismiss()
    }
}

/// One card per reading level with a sample sentence, for a grown-up to pick how facts read.
struct ReadingLevelPicker: View {
    @Binding var selection: ReadingLevel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Reading level")
                    .appFont(.title, 22)
                    .foregroundStyle(Palette.ink.color)
                Text("Grown-ups: pick how the facts read. Kids can tap Easier or Harder on any fact.")
                    .appFont(.body, 15)
                    .foregroundStyle(Palette.inkSoft.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(ReadingLevel.allCases) { level in
                Button {
                    selection = level
                } label: {
                    row(for: level)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == level ? .isSelected : [])
                .accessibilityIdentifier("editor.level.\(level.rawValue)")
            }
        }
        .frame(maxWidth: 520)
    }

    private func row(for level: ReadingLevel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "\(level.number). \(level.title)")
                    .appFont(.title, 18)
                    .foregroundStyle(Palette.ink.color)
                Spacer()
                Text(level.lexileBand)
                    .appFont(.caption, 13)
                    .foregroundStyle(Palette.inkSoft.color)
            }
            Text(level.audience)
                .appFont(.caption, 13)
                .foregroundStyle(Palette.inkSoft.color)
            Text(level.sample)
                .appFont(.body, min(level.captionSize - 4, 22))
                .foregroundStyle(Palette.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.card.color))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selection == level ? Palette.coralDeep.color : .clear, lineWidth: 3)
        )
    }
}

/// Settings page for one explorer's reading level; each tap saves right away.
struct ExplorerReadingLevelView: View {
    let profiles: ProfileStore
    let profile: ExplorerProfile

    private var selection: Binding<ReadingLevel> {
        Binding(
            get: { profiles.profiles.first { $0.id == profile.id }?.readingLevel ?? profile.readingLevel },
            set: { profiles.setReadingLevel($0, for: profile.id) }
        )
    }

    var body: some View {
        ScrollView {
            ReadingLevelPicker(selection: selection)
                .padding(24)
                .frame(maxWidth: .infinity)
        }
        .background(SkyBackground())
        .navigationTitle("\(profile.name)'s reading level")
        .navigationBarTitleDisplayMode(.inline)
    }
}
