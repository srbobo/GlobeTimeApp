import SwiftUI

/// Settings › Accessibility: accessible mode for explorers who find flicking and touching the globe hard.
struct AccessibleModeSection: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Section {
            Toggle(isOn: $settings.accessibleMode) {
                Label("Accessible mode", systemImage: "hand.raised.fill")
            }
            .accessibilityIdentifier("settings.accessibleMode")
        } header: {
            Text("Accessibility")
        } footer: {
            Text("""
                 For explorers who find flicking or touching the globe hard, and for VoiceOver and Switch Control. \
                 The globe ignores touches. A Spin button turns it, and after \(Int(GlobeController.autoSpinDuration)) \
                 seconds it stops by itself on a random place you can see.
                 """)
        }
    }
}
