import SwiftUI

/// Settings › Voice: who reads, how fast, and whether facts read automatically.
struct VoiceSection: View {
    let model: AppModel
    let session: GameSession

    private var settings: AppSettings { model.settings }

    var body: some View {
        Section("Voice") {
            Picker("Reader", selection: voiceBinding) {
                ForEach(model.voiceChoices) { choice in
                    Text(choice.name).tag(choice.id)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.voice")
            Text(VoiceCatalog.choice(id: settings.voiceId, family: model.familyVoices.voices).detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
            statusRow
            VStack(alignment: .leading) {
                Text("Reading speed")
                Slider(value: speedBinding, in: VoiceSettings.minimumSpeed...VoiceSettings.maximumSpeed) {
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
        }
    }

    @ViewBuilder private var statusRow: some View {
        switch model.voiceStatus {
        case .idle, .loading:
            HStack(spacing: 10) {
                ProgressView()
                Text("Getting the voice ready. The very first time takes about a minute.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("settings.voiceLoading")
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(Palette.coral.color)
                .accessibilityIdentifier("settings.voiceError")
        case .ready:
            EmptyView()
        }
    }

    private var voiceBinding: Binding<String> {
        Binding(get: { VoiceCatalog.choice(id: settings.voiceId, family: model.familyVoices.voices).id },
                set: { settings.voiceId = $0 })
    }

    private var speedBinding: Binding<Double> {
        Binding(get: { settings.voiceSpeed }, set: { settings.voiceSpeed = $0 })
    }

    private var autoReadBinding: Binding<Bool> {
        Binding(get: { settings.autoRead }, set: { settings.autoRead = $0 })
    }
}

/// Settings › Family voices: record a grown-up so facts are read in their voice.
/// The recording sheet and delete dialog live on `SettingsSheet`, since a sheet attached
/// to a lazily loaded Form row does not always present.
struct FamilyVoicesSection: View {
    let model: AppModel
    @Binding var isRecording: Bool
    @Binding var voiceToDelete: FamilyVoice?

    var body: some View {
        Section("Family voices") {
            ForEach(model.familyVoices.voices) { voice in
                VStack(alignment: .leading, spacing: 2) {
                    Text(voice.name)
                        .foregroundStyle(Palette.ink.color)
                    Text("Recorded \(voice.createdAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { voiceToDelete = voice }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("settings.familyVoice.\(voice.name)")
            }
            Button {
                isRecording = true
            } label: {
                Label("Record a family voice", systemImage: "mic.fill")
            }
            .disabled(model.voice == nil && !model.configuration.isUITesting)
            .accessibilityIdentifier("settings.recordVoice")
            Text("A grown-up reads a short story for about 30 seconds, and Globe Time learns to read facts in their "
                 + "voice. It all happens on this iPhone; the recording is deleted afterward. Swipe a voice to delete it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
