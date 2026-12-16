import Foundation

public struct PathGuard: Sendable {
    private let rules: [GuardRule]
    private let bundleIdentifier: String
    private let inspector: any FileSystemInspecting

    public init(environment: GuardEnvironment) {
        self.init(environment: environment, inspector: SystemFileInspector())
    }

    init(environment: GuardEnvironment, inspector: any FileSystemInspecting) {
        rules = GuardRuleBook.rules(for: environment)
        bundleIdentifier = environment.bundleIdentifier.lowercased()
        self.inspector = inspector
    }

    public func verdict(for url: URL) -> GuardVerdict {
        guard let item = PathNormalizer.normalize(url) else { return .refused(.invalidPath) }
        return verdict(for: item)
    }

    func verdict(for item: NormalizedItem) -> GuardVerdict {
        if let reason = refusal(for: item.location) {
            return .refused(reason)
        }
        if let target = item.linkTarget {
            if let reason = refusal(for: target) {
                return .refused(reason)
            }
        } else if let reason = refusalForContents(of: item.location) {
            return .refused(reason)
        }
        return .allowed(PathNormalizer.storedURL(of: item.location))
    }

    func ruleRefusal(for item: NormalizedItem) -> GuardReason? {
        refusal(for: item.location) ?? item.linkTarget.flatMap(refusal)
    }

    private func refusal(for path: NormalizedPath) -> GuardReason? {
        if let rule = rules.first(where: { $0.covers(path) }) ?? rules.first(where: { $0.isTakenAlong(byRemoving: path) }) {
            return rule.reason
        }
        if let reason = refusalForPackages(along: path) {
            return reason
        }
        return volumeRefusal(for: path)
    }

    private func refusalForPackages(along path: NormalizedPath) -> GuardReason? {
        var location = URL(filePath: "/")
        for component in NormalizedPath.components(of: path.path) {
            location.append(path: component)
            if let reason = refusal(forPackageAt: location) {
                return reason
            }
        }
        return nil
    }

    private func refusalForContents(of folder: NormalizedPath) -> GuardReason? {
        guard (try? folder.url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { return nil }
        var unreadable = false
        guard let enumerator = FileManager.default.enumerator(
            at: folder.url,
            includingPropertiesForKeys: [],
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in
                unreadable = true
                return false
            }
        ) else { return .invalidPath }
        for case let url as URL in enumerator {
            if let reason = refusal(forPackageAt: url) {
                return reason
            }
        }
        return unreadable ? .invalidPath : nil
    }

    private func refusal(forPackageAt url: URL) -> GuardReason? {
        switch NormalizedPath.foldedKey(url.pathExtension) {
        case "photoslibrary":
            return .photos
        case "app":
            guard let identifier = inspector.bundleIdentifier(ofBundleAt: url)?.lowercased() else { return nil }
            if identifier == bundleIdentifier {
                return .ownApp
            }
            return identifier.hasPrefix("com.apple.") ? .appleApp : nil
        default:
            return nil
        }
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
        if !volume.isBrowsable && !volume.isBootVolume {
            return .system
        }
        if let root = NormalizedPath(resolving: volume.root), root.isSameItem(as: path) {
            return .volumeRoot
        }
        return volume.isBootVolume ? nil : otherDiskRefusal(for: path, root: volume.root)
    }

    private func otherDiskRefusal(for path: NormalizedPath, root: URL) -> GuardReason? {
        guard let root = NormalizedPath(resolving: root) else { return .invalidPath }
        let parts = Array(path.nameKeys.dropFirst(root.nameKeys.count))
        switch parts.first {
        case "system":
            return .system
        case "users":
            guard parts.count > 3 else { return .otherUser }
            let name = NormalizedPath.components(of: path.path).dropFirst(root.nameKeys.count + 1).first ?? parts[1]
            let rules = GuardRuleBook.dataRules(home: root.url.appending(path: "Users/\(name)"))
            let rule = rules.first { $0.covers(path) } ?? rules.first { $0.isTakenAlong(byRemoving: path) }
            return rule?.reason
        default:
            return nil
        }
    }
}
