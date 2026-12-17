import CleanCore
import SwiftUI

struct OnboardingView: View {
    let finish: () -> Void

    @State private var step = OnboardingStep.welcome
    @State private var hasDiskAccess = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: step.symbolName)
                .font(.largeTitle)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(step.title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(step.message)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if step == .diskAccess {
                diskAccess
            }
            Spacer()
            HStack {
                Button("Back") {
                    move(by: -1)
                }
                .disabled(step == .welcome)
                Spacer()
                Text("Step \(step.rawValue + 1) of \(OnboardingStep.allCases.count)")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(step == .menuBar ? "Start" : "Continue") {
                    if step == .menuBar {
                        finish()
                    } else {
                        move(by: 1)
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 460, height: 320)
        .task(id: step) {
            while step == .diskAccess, !Task.isCancelled {
                hasDiskAccess = !FullDiskAccess.isMissing
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    @ViewBuilder
    private var diskAccess: some View {
        if hasDiskAccess {
            Label("Full Disk Access is on", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            Button("Open Full Disk Access Settings…") {
                Permissions.openSettings(for: .fullDiskAccess)
            }
        }
    }

    private func move(by offset: Int) {
        step = OnboardingStep(rawValue: step.rawValue + offset) ?? step
    }
}
