import Foundation

public struct PathGuard: Sendable {
    private let rules: [GuardRule]
    private let inspector: any FileSystemInspecting

    public init(environment: GuardEnvironment, inspector: any FileSystemInspecting = SystemFileInspector()) {
        rules = GuardRuleBook.rules(for: environment)
        self.inspector = inspector
    }

    public func verdict(for url: URL) -> GuardVerdict {
        guard let item = PathNormalizer.normalize(url) else { return .refused(.invalidPath) }
        if let reason = refusal(for: item.location) {
            return .refused(reason)
        }
        if let target = item.linkTarget, let reason = refusal(for: target) {
            return .refused(reason)
        }
        return .allowed(item.location.url)
    }

    private func refusal(for path: NormalizedPath) -> GuardReason? {
        if let rule = rules.first(where: { $0.covers(path) }) ?? rules.first(where: { $0.wouldBeTakenWith(path) }) {
            return rule.reason
        }
        if path.nameKeys.contains(where: { $0.hasSuffix(".photoslibrary") }) {
            return .photos
        }
        if isInsideAppleApp(path) {
            return .appleApp
        }
        return volumeRefusal(for: path)
    }

    private func isInsideAppleApp(_ path: NormalizedPath) -> Bool {
        var bundle = URL(filePath: "/")
        for component in path.path.split(separator: "/") {
            bundle.append(path: String(component))
            guard component.lowercased().hasSuffix(".app") else { continue }
            if inspector.bundleIdentifier(ofBundleAt: bundle)?.lowercased().hasPrefix("com.apple.") == true {
                return true
            }
        }
        return false
    }

    private func volumeRefusal(for path: NormalizedPath) -> GuardReason? {
        guard let volume = inspector.volume(containing: path.url) else { return .invalidPath }
        if volume.isTimeMachine {
            return .timeMachine
        }
        if volume.isNetwork {
            return .networkVolume
        }
        if volume.isReadOnly {
            return .readOnlyVolume
        }
        if let root = NormalizedPath(resolving: volume.root), root.isSameItem(as: path) {
            return .volumeRoot
        }
        return nil
    }
}
