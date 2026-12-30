import SwiftUI
import UIKit

/// Grown-up settings: which voice reads, how fast, and whether facts auto-play.
struct SettingsSheet: View {
    let model: AppModel
    let session: GameSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var confirmReset = false
    @State private var editingExplorer: ExplorerProfile?
    @State private var explorerToDelete: ExplorerProfile?
    @State private var recordingVoice = false
    @State private var voiceToDelete: FamilyVoice?

    /// Settings › Language: the app follows the language iOS picked for it, which a grown-up changes in the Settings app.
    private var languageSection: some View {
        Section {
            HStack {
                Text("Language")
                Spacer()
                Text(verbatim: AppLanguage.current.nativeName)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.language")
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Label("Change language in Settings", systemImage: "gearshape.fill")
            }
            .accessibilityIdentifier("settings.language.change")
        } header: {
            Text("Language")
        } footer: {
            Text("""
                 Globe Time speaks the language chosen for it in the Settings app. \
                 Open Settings › Apps › Globe Time › Language to change it.
                 """)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(model.profiles.profiles) { profile in
                        NavigationLink {
                            ExplorerReadingLevelView(profiles: model.profiles, profile: profile)
                        } label: {
                            HStack(spacing: 12) {
                                ExplorerAvatarView(kind: profile.avatar)
                                    .frame(width: 36, height: 36)
                                Text(profile.name)
                                    .foregroundStyle(Palette.ink.color)
                                Spacer()
                                Text(verbatim: "\(profile.readingLevel.number). \(profile.readingLevel.title)")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("settings.readingLevel.\(profile.name)")
                    }
                } header: {
                    Text("Reading level")
                } footer: {
                    Text("""
                         Each explorer has their own reading level, from Starter (just learning to read) \
                         to Storyteller (read aloud by a grown-up or the voice).
                         """)
                }

                languageSection
                VoiceSection(model: model, session: session)
                if AppLanguage.current.usesNaturalVoice {
                    FamilyVoicesSection(model: model, isRecording: $recordingVoice, voiceToDelete: $voiceToDelete)
                }
                AccessibleModeSection(settings: model.settings)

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
                    Text("""
                         Globe Time keeps a family tradition going: spin the globe, stop it with a finger, \
                         and learn something wonderful about wherever you land.
                         """)
                        .font(.footnote)
                    Text("""
                         Map shapes from Natural Earth (public domain). Natural voice by Chatterbox from Resemble AI (MIT), \
                         running entirely on this device; where it can't run, Apple's built-in voice reads.
                         """)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    // Settings sits behind the grown-ups gate, so these are the app's only links out (Kids Category rule).
                    Link(destination: AppLinks.privacyPolicy) {
                        Label("Privacy policy", systemImage: "hand.raised.fill")
                    }
                    .accessibilityIdentifier("settings.privacyPolicy")
                    Link(destination: AppLinks.support) {
                        Label("Help & support", systemImage: "questionmark.circle.fill")
                    }
                    .accessibilityIdentifier("settings.support")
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
                    .presentationSizing(.page)
            }
            .sheet(isPresented: $recordingVoice) {
                // Page-sized on iPad, so the story and the Save button fit without scrolling.
                VoiceRecordingView(model: model)
                    .presentationSizing(.page)
            }
            .confirmationDialog("Delete \(voiceToDelete?.name ?? "this voice")?",
                                isPresented: Binding(get: { voiceToDelete != nil }, set: { if !$0 { voiceToDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let voice = voiceToDelete { model.deleteFamilyVoice(id: voice.id) }
                    voiceToDelete = nil
                }
                Button("Cancel", role: .cancel) { voiceToDelete = nil }
            } message: {
                Text("Globe Time will go back to the narrator voice. You can record it again any time.")
            }
            .confirmationDialog("Delete \(explorerToDelete?.name ?? String(localized: "this explorer"))?",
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
}
