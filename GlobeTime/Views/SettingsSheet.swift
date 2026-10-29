import SwiftUI

/// Grown-up settings: which voice reads, how fast, and whether facts auto-play.
struct SettingsSheet: View {
    let model: AppModel
    let session: GameSession
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    @State private var editingExplorer: ExplorerProfile?
    @State private var explorerToDelete: ExplorerProfile?

    private var settings: AppSettings { model.settings }

    var body: some View {
        NavigationStack {
            Form {
                Section("Voice") {
                    if model.voices.isEmpty {
                        Text("Using the best voice on this device.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Reader", selection: voiceBinding) {
                            Text("Best available").tag("")
                            ForEach(model.voices) { voice in
                                Text("\(voice.name) · \(voice.qualityTitle)").tag(voice.identifier)
                            }
                        }
                        .accessibilityIdentifier("settings.voice")
                    }
                    VStack(alignment: .leading) {
                        Text("Reading speed")
                        Slider(value: rateBinding, in: VoiceSettings.minimumRate...VoiceSettings.maximumRate) {
                            Text("Reading speed")
                        } minimumValueLabel: {
                            Image(systemName: "tortoise.fill")
                        } maximumValueLabel: {
                            Image(systemName: "hare.fill")
                        }
                        .accessibilityIdentifier("settings.rate")
                    }
                    Toggle("Read facts aloud automatically", isOn: autoReadBinding)
                        .accessibilityIdentifier("settings.autoRead")
                    Button {
                        session.speak("Hello! I am so excited for Globe Time tonight.")
                    } label: {
                        Label("Try the voice", systemImage: "speaker.wave.2.fill")
                    }
                    .accessibilityIdentifier("settings.tryVoice")
                    Text("For the most natural voice, download a Premium or Enhanced English voice in "
                         + "Settings › Accessibility › Spoken Content › Voices.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Explorers") {
                    ForEach(model.profiles.profiles) { profile in
                        Button {
                            editingExplorer = profile
                        } label: {
                            HStack(spacing: 12) {
                                ExplorerAvatarView(kind: profile.avatar)
                                    .frame(width: 36, height: 36)
                                Text(profile.name)
                                    .foregroundStyle(Palette.ink.color)
                                Spacer()
                                Text("\(profile.readingLevel.title) · \(model.profiles.progress(for: profile.id).masteredCount) mastered")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { explorerToDelete = profile }
                        }
                        .accessibilityIdentifier("settings.explorer.\(profile.name)")
                    }
                    Text("Tap an explorer to change their name, avatar, or reading level. Swipe to delete.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Facts") {
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Start \(session.explorerName)'s stars over", systemImage: "arrow.counterclockwise")
                    }
                    .accessibilityIdentifier("settings.reset")
                    Text("Every place has 25 facts. Each fact earns a star each time it is heard, and three stars unlock it for the quiz.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("About") {
                    Text("Globe Time keeps a family tradition going: spin the globe, stop it with a finger, "
                         + "and learn something wonderful about wherever you land.")
                        .font(.footnote)
                    Text("Map shapes from Natural Earth (public domain). Voices by Apple, on your device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("settings.done")
                }
            }
            .sheet(item: $editingExplorer) { profile in
                ProfileEditorView(profiles: model.profiles, editing: profile)
            }
            .confirmationDialog("Delete \(explorerToDelete?.name ?? "explorer")?",
                                isPresented: Binding(get: { explorerToDelete != nil }, set: { if !$0 { explorerToDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let profile = explorerToDelete {
                        if profile.id == model.profiles.activeProfileId { session.switchExplorer() }
                        model.profiles.deleteProfile(id: profile.id)
                    }
                    explorerToDelete = nil
                }
                Button("Cancel", role: .cancel) { explorerToDelete = nil }
            } message: {
                Text("Their stars, streak, and quiz progress will be erased. This cannot be undone.")
            }
            .confirmationDialog("Start \(session.explorerName)'s stars over?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Start over", role: .destructive) { session.resetProgress() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every fact goes back to zero stars, and the quiz locks again. The streak is kept.")
            }
        }
    }

    private var voiceBinding: Binding<String> {
        Binding(get: { settings.voiceIdentifier ?? "" },
                set: { settings.voiceIdentifier = $0.isEmpty ? nil : $0 })
    }

    private var rateBinding: Binding<Double> {
        Binding(get: { settings.speechRate }, set: { settings.speechRate = $0 })
    }

    private var autoReadBinding: Binding<Bool> {
        Binding(get: { settings.autoRead }, set: { settings.autoRead = $0 })
    }
}
