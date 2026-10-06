import SwiftUI

/// Grown-up settings: which voice reads, how fast, and whether facts auto-play.
struct SettingsSheet: View {
    let model: AppModel
    let session: GameSession
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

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

                Section("Facts") {
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Start all facts over", systemImage: "arrow.counterclockwise")
                    }
                    .accessibilityIdentifier("settings.reset")
                    Text("Every place has 25 facts. Each one is heard once before any repeat.")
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
            .confirmationDialog("Start all facts over?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Start over", role: .destructive) { session.resetProgress() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Facts you have already heard will be told again.")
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
