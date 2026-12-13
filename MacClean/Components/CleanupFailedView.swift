import CleanCore
import SwiftUI

struct CleanupFailedView: View {
    let error: PermanentDeletionError
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "xmark.octagon.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            Text("Nothing Was Deleted")
                .font(.title2.bold())
            Text(error.explanation)
                .multilineTextAlignment(.center)
            HStack {
                Spacer()
                Button("Close", action: onClose)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
