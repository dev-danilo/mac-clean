import AppKit
import CleanCore
import SwiftUI

struct HoldToConfirmButton: View {
    let title: LocalizedStringResource
    let onConfirm: (DeletionConfirmation.Gesture) -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @State private var fullKeyboardAccess = NSApp.isFullKeyboardAccessEnabled
    @State private var asksInDialog = false
    @State private var dialogHold = HoldToConfirm()
    @State private var confirmations = 0

    var body: some View {
        Group {
            if voiceOverEnabled || fullKeyboardAccess {
                Button(role: .destructive) {
                    asksInDialog = true
                } label: {
                    Text(title)
                        .frame(minWidth: 220)
                }
                .buttonStyle(.glassProminent)
                .tint(.red)
            } else {
                HoldGestureButton(title: title, onConfirm: confirm) {
                    asksInDialog = true
                }
            }
        }
        .confirmationDialog(Text(title), isPresented: $asksInDialog) {
            Button(role: .destructive) {
                if let gesture = dialogHold.confirmInAccessibleDialog() {
                    confirm(gesture)
                }
            } label: {
                Text(title)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
        .sensoryFeedback(.levelChange, trigger: confirmations)
        .task {
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification).map({ _ in () }) {
                fullKeyboardAccess = NSApp.isFullKeyboardAccessEnabled
            }
        }
    }

    private func confirm(_ gesture: DeletionConfirmation.Gesture) {
        confirmations += 1
        SoundEffect.click.play()
        onConfirm(gesture)
    }
}
