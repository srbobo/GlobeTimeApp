import SwiftUI

/// Grown-ups record about 30 seconds of the script; Chatterbox learns the voice on
/// this device, the recording is deleted, and the new voice appears in the picker.
struct VoiceRecordingView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var recorder = VoiceRecorder()
    @State private var name = ""
    @State private var hasConsent = false
    @State private var isSaving = false
    @State private var saveError: String?

    /// Questions, a whisper, and an exclamation give the clone a wide range of the voice.
    static let script = [
        "Hello, explorers! Tonight we are spinning the globe to see where we land.",
        "Will it be a snowy mountain, a busy city, or the deep blue ocean?",
        "Shh, listen closely: the wind is whispering across the desert sand.",
        "Wow, look at that! A giraffe is stretching its long neck to reach the very top of a tree.",
        "Every place on Earth has a story, and I can't wait to tell you this one. Ready? Let's go!",
    ].joined(separator: " ")

    private var canRecord: Bool { hasConsent && !isSaving }

    private var canSave: Bool {
        FamilyVoice.cleanedName(name) != nil && hasConsent && recorder.recordedURL != nil
            && recorder.isLongEnough && !isSaving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Whose voice? (like Grandpa)", text: $name)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier("voiceRecord.name")
                    Toggle("This is my voice, or the person reading has said yes", isOn: $hasConsent)
                        .accessibilityIdentifier("voiceRecord.consent")
                } footer: {
                    Text("Only record someone who has agreed. The voice stays on this \(DeviceName.current), and everything "
                         + "Globe Time says with it carries an inaudible watermark marking it as AI-made.")
                }

                Section("Read this aloud, with feeling") {
                    Text(Self.script)
                        .font(Typography.body(18))
                        .foregroundStyle(Palette.ink.color)
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("voiceRecord.script")
                }

                Section {
                    recordButton
                    if recorder.state == .recording || recorder.recordedURL != nil {
                        progressRow
                    }
                    if recorder.recordedURL != nil {
                        Button {
                            recorder.togglePlayback()
                        } label: {
                            Label(recorder.isPlayingBack ? "Stop listening" : "Listen back",
                                  systemImage: recorder.isPlayingBack ? "stop.fill" : "play.fill")
                        }
                        .disabled(isSaving)
                        .accessibilityIdentifier("voiceRecord.listen")
                    }
                } footer: {
                    Text(statusText)
                        .accessibilityIdentifier("voiceRecord.status")
                }

                Section {
                    Button(action: save) {
                        HStack {
                            Label(isSaving ? "Learning the voice…" : "Save voice", systemImage: "checkmark.circle.fill")
                            if isSaving {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(!canSave)
                    .accessibilityIdentifier("voiceRecord.save")
                }
            }
            .navigationTitle("New family voice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        recorder.discard()
                        dismiss()
                    }
                    .disabled(isSaving)
                    .accessibilityIdentifier("voiceRecord.cancel")
                }
            }
            .interactiveDismissDisabled(isSaving || recorder.state == .recording)
            .onDisappear { if !isSaving { recorder.discard() } }
        }
    }

    private var recordButton: some View {
        Button {
            if recorder.state == .recording {
                recorder.stop()
            } else {
                Task { await recorder.start() }
            }
        } label: {
            Label(recordTitle, systemImage: recorder.state == .recording ? "stop.circle.fill" : "record.circle")
                .foregroundStyle(canRecord ? Palette.coral.color : Palette.inkSoft.color)
        }
        .disabled(!canRecord)
        .accessibilityIdentifier("voiceRecord.record")
    }

    private var recordTitle: String {
        switch recorder.state {
        case .recording: return "Stop recording"
        case .recorded: return "Record again"
        default: return "Start recording"
        }
    }

    private var progressRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: min(recorder.elapsed, VoiceRecorder.targetSeconds), total: VoiceRecorder.targetSeconds)
                .tint(recorder.isLongEnough ? Palette.mint.color : Palette.sunshine.color)
            HStack {
                Text("\(Int(recorder.elapsed)) seconds")
                    .monospacedDigit()
                Spacer()
                if recorder.state == .recording {
                    Capsule()
                        .fill(Palette.coral.color)
                        .frame(width: 8 + 80 * recorder.level, height: 8)
                        .animation(.easeOut(duration: 0.1), value: recorder.level)
                        .accessibilityHidden(true)
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private var statusText: String {
        if let saveError { return saveError }
        switch recorder.state {
        case .idle:
            return hasConsent ? "Find a quiet room, hold the \(DeviceName.current) a hand's width from your mouth, and read the whole story."
                : "Turn on the permission switch above to start recording."
        case .recording:
            return recorder.isLongEnough ? "Sounding great. Keep reading to the end, then tap Stop."
                : "Keep reading. A voice needs at least \(Int(VoiceRecorder.minimumSeconds)) seconds."
        case .recorded:
            return recorder.isLongEnough ? "Listen back if you like, then save the voice."
                : "That was a bit short. Record again and read the whole story."
        case .micDenied:
            return "Globe Time needs the microphone. Turn it on in Settings › Globe Time."
        case .failed(let message):
            return message
        }
    }

    private func save() {
        guard let recording = recorder.recordedURL else { return }
        isSaving = true
        saveError = nil
        let seconds = recorder.elapsed
        Task {
            do {
                _ = try await model.addFamilyVoice(name: name, recording: recording, seconds: seconds)
                recorder.discard()
                isSaving = false
                dismiss()
            } catch {
                isSaving = false
                saveError = "The voice could not be learned: \(error.localizedDescription)"
            }
        }
    }
}
