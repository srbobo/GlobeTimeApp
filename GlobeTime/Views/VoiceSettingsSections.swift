import SwiftUI

/// Settings › Voice: which engine and voice read, how fast, and whether facts read automatically.
struct VoiceSection: View {
    let model: AppModel
    let session: GameSession

    private var settings: AppSettings { model.settings }

    /// The natural voice and its narrators speak English only; other languages read with Apple's voice.
    private var offersNaturalVoice: Bool { AppLanguage.current.usesNaturalVoice }

    var body: some View {
        Section {
            if offersNaturalVoice { naturalVoiceRows }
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
                session.speak(String(localized: "Hello! I am so excited for Globe Time tonight.",
                                     comment: "Sample sentence read aloud by the Try the voice button"))
            } label: {
                Label("Try the voice", systemImage: "speaker.wave.2.fill")
            }
            .accessibilityIdentifier("settings.tryVoice")
        } header: {
            Text("Voice")
        } footer: {
            if !offersNaturalVoice {
                Text("""
                     The natural AI voice and family voices speak English only, \
                     so this language is read by Apple's built-in voice on this device.
                     """)
                    .accessibilityIdentifier("settings.voice.englishOnly")
            }
        }
    }

    /// Engine, narrator, and status rows: English only.
    @ViewBuilder private var naturalVoiceRows: some View {
        engineRows
        Picker("Reader", selection: voiceBinding) {
            ForEach(model.voiceChoices) { choice in
                Text(choice.name).tag(choice.id)
            }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("settings.voice")
        Text(model.selectedVoiceChoice.detail)
            .font(.footnote)
            .foregroundStyle(.secondary)
        if model.voicePlan.engine == .natural { statusRow }
    }

    /// The engine picker on devices that can run the natural voice, and why Apple's voice is reading when it is.
    @ViewBuilder private var engineRows: some View {
        let plan = model.voicePlan
        if model.hardwareLimitation == nil {
            Picker("Voice engine", selection: engineBinding) {
                ForEach(VoiceEnginePreference.allCases) { preference in
                    Text(preference.title).tag(preference)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.voiceEngine")
        }
        if let limitation = plan.limitation {
            let explanation = limitation.explanation(device: DeviceName.current)
            Label(explanation, systemImage: "info.circle.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)
                // VoiceOver reads the sentence, not the icon's name.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(explanation)
                .accessibilityIdentifier("settings.voiceLimitation")
            if limitation.canRetry {
                Button {
                    model.retryNaturalVoice()
                } label: {
                    Label("Try the natural voice again", systemImage: "arrow.clockwise")
                }
                .accessibilityIdentifier("settings.retryNaturalVoice")
            }
        } else if plan.engine == .system {
            Text("Apple's built-in voice reads. Add an Enhanced or Premium English voice in the Settings app "
                 + "(Accessibility › Spoken Content › Voices) and Globe Time will use it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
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
                .foregroundStyle(Palette.coralDeep.color)
                .accessibilityIdentifier("settings.voiceError")
        case .ready:
            EmptyView()
        }
    }

    private var voiceBinding: Binding<String> {
        Binding(get: { model.selectedVoiceChoice.id }, set: { settings.voiceId = $0 })
    }

    private var engineBinding: Binding<VoiceEnginePreference> {
        Binding(get: { settings.voiceEngine }, set: { model.setVoiceEngine($0) })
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
            .disabled(!model.canRecordFamilyVoices)
            .accessibilityIdentifier("settings.recordVoice")
            Text(footnote)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("settings.familyVoicesNote")
        }
    }

    private var footnote: String {
        let device = DeviceName.current
        if !model.canRecordFamilyVoices {
            return "Family voices use the natural AI voice, which this \(device) can't run."
        }
        let about = "A grown-up reads a short story for about 30 seconds, and Globe Time learns to read facts in their "
            + "voice. It all happens on this \(device); the recording is deleted afterward. Swipe a voice to delete it."
        if model.voicePlan.engine == .system, !model.familyVoices.voices.isEmpty {
            return about + " Family voices read only while the natural AI voice is on."
        }
        return about
    }
}
