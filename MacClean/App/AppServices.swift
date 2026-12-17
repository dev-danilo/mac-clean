import AppKit
import CleanCore
import Foundation
import Observation

@Observable
final class AppServices {
    nonisolated static let bundleIdentifier = Bundle.main.bundleIdentifier ?? "local.macclean"
    nonisolated static let supportFolder = URL.applicationSupportDirectory.appending(path: bundleIdentifier, directoryHint: .isDirectory)

    let cleanup: CleanupServices?
    let policy: RemovalPolicy?
    let protectedItems: ProtectedItemsStore?
    let startupError: String?
    let duplicateScope = DuplicateScope()
    nonisolated static let userTrash = (try? FileManager.default.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: nil, create: false))
        ?? URL.homeDirectory.appending(path: ".Trash", directoryHint: .isDirectory)

    init(bundle: Bundle = .main) {
        let identifier = bundle.bundleIdentifier ?? Self.bundleIdentifier
        let support = Self.supportFolder
        do {
            let protectedItems = try ProtectedItemsStore(fileURL: support.appending(path: "protected-items.json"))
            let ledger = try SpaceLedger(fileURL: support.appending(path: "space-ledger.json"))
            let policy = RemovalPolicy(
                pathGuard: PathGuard(environment: .current(appBundle: bundle.bundleURL, bundleIdentifier: identifier)),
                protectedItems: protectedItems
            )
            cleanup = CleanupServices(policy: policy, userTrash: Self.userTrash, ledger: ledger, xcodeCandidates: Self.xcodeCandidates)
            self.policy = policy
            self.protectedItems = protectedItems
            startupError = nil
        } catch {
            cleanup = nil
            policy = nil
            protectedItems = nil
            startupError = error.localizedDescription
        }
    }

    nonisolated static func xcodeCandidates() -> [URL] {
        NSWorkspace.shared.urlsForApplications(withBundleIdentifier: "com.apple.dt.Xcode")
            .map { $0.appending(path: "Contents/Developer", directoryHint: .isDirectory) }
            + [URL(filePath: "/Applications/Xcode.app/Contents/Developer", directoryHint: .isDirectory)]
    }
}
