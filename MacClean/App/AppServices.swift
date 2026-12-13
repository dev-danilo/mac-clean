import CleanCore
import Foundation
import Observation

@Observable
final class AppServices {
    let cleanup: CleanupServices?
    let protectedItems: ProtectedItemsStore?
    let startupError: String?

    init(bundle: Bundle = .main) {
        let identifier = bundle.bundleIdentifier ?? "local.macclean"
        let support = URL.applicationSupportDirectory.appending(path: identifier, directoryHint: .isDirectory)
        do {
            let protectedItems = try ProtectedItemsStore(fileURL: support.appending(path: "protected-items.json"))
            let ledger = try SpaceLedger(fileURL: support.appending(path: "space-ledger.json"))
            let policy = RemovalPolicy(
                pathGuard: PathGuard(environment: .current(appBundle: bundle.bundleURL, bundleIdentifier: identifier)),
                protectedItems: protectedItems
            )
            let userTrash = (try? FileManager.default.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: nil, create: false))
                ?? URL.homeDirectory.appending(path: ".Trash", directoryHint: .isDirectory)
            cleanup = CleanupServices(
                trash: TrashService(policy: policy),
                permanent: PermanentDeleteService(policy: policy, userTrash: userTrash),
                ledger: ledger
            )
            self.protectedItems = protectedItems
            startupError = nil
        } catch {
            cleanup = nil
            protectedItems = nil
            startupError = error.localizedDescription
        }
    }
}
