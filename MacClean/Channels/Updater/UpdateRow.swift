import AppKit
import CleanCore
import Scanners
import SwiftUI

struct UpdateRow: View {
    let update: AppUpdate
    let status: UpdateStatus?
    let onUpdate: () -> Void
    let onQuitAndUpdate: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var showsSummary = false

    var body: some View {
        HStack {
            Image(nsImage: NSWorkspace.shared.icon(forFile: update.app.path(percentEncoded: false)))
                .resizable()
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(verbatim: update.name)
                HStack {
                    Text("\(update.installedVersion) to \(update.newVersion)")
                        .monospacedDigit()
                    Text(update.source.title)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if case .failed(let error) = status {
                    Text(Self.message(error))
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if let notes = update.notes {
                Button("Release Notes") {
                    openURL(notes)
                }
                .buttonStyle(.link)
            } else if let summary = update.summary {
                Button("Release Notes") {
                    showsSummary = true
                }
                .buttonStyle(.link)
                .popover(isPresented: $showsSummary) {
                    ScrollView {
                        Text(verbatim: summary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                    .frame(width: 360, height: 260)
                }
            }
            action
        }
    }

    @ViewBuilder
    private var action: some View {
        switch status {
        case .installing:
            ProgressView()
                .controlSize(.small)
        case .installed:
            Label("Updated", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed(let error):
            if let page = update.page {
                Button("Open Website") {
                    openURL(page)
                }
            }
            if update.package != nil {
                if error == .appIsOpen {
                    Button("Quit and Update", action: onQuitAndUpdate)
                } else {
                    Button("Try Again", action: onUpdate)
                }
            }
        case nil:
            if update.package != nil {
                Button("Update", action: onUpdate)
            } else if update.source == .appStore, let page = update.page {
                Button("Open App Store") {
                    var components = URLComponents(url: page, resolvingAgainstBaseURL: false)
                    components?.scheme = "macappstore"
                    openURL(components?.url ?? page)
                }
            } else if let page = update.page {
                Button("Open Website") {
                    openURL(page)
                }
            }
        }
    }

    private static func message(_ error: UpdateError) -> LocalizedStringResource {
        switch error {
        case .appIsOpen: "Quit the app and try again."
        case .needsInstaller: "This app needs its own installer."
        case .refused: "This app is protected."
        case .downloadFailed: "The download failed."
        case .checksumMismatch: "The download does not match what the developer published."
        case .differentSignature: "The new version is signed by someone else. Nothing was changed."
        case .rejectedByGatekeeper: "Gatekeeper rejected the new version. Nothing was changed."
        case .notInstallable, .unreadablePackage, .wrongApp, .notNewer: "This package can't be installed from here."
        case .replaceFailed: "The app could not be replaced. If it is missing, take it back from the Trash."
        }
    }
}

extension UpdateSource {
    var title: LocalizedStringResource {
        switch self {
        case .sparkle: "Developer feed"
        case .appStore: "App Store"
        case .homebrew: "Homebrew"
        case .electron: "Developer releases"
        }
    }
}
