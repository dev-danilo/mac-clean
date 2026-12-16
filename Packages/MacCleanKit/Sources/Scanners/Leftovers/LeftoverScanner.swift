import Foundation
import SystemTools

public struct LeftoverScanner: Sendable {
    private struct Claim {
        let entry: LibraryEntry
        let isShared: Bool
        let isExact: Bool
    }

    private let home: URL
    private let systemLibrary: URL
    private let ownIdentifier: String
    private let isVisible: @Sendable (URL) -> Bool
    private let isKnownApp: @Sendable (String) -> Bool
    private let signatures: SignatureReader
    private let measurer = ItemMeasurer()

    public init(
        home: URL,
        systemLibrary: URL = URL(filePath: "/Library", directoryHint: .isDirectory),
        ownIdentifier: String,
        isVisible: @escaping @Sendable (URL) -> Bool,
        isKnownApp: @escaping @Sendable (String) -> Bool = { _ in false }
    ) {
        self.init(
            home: home, systemLibrary: systemLibrary, ownIdentifier: ownIdentifier, isVisible: isVisible, isKnownApp: isKnownApp,
            signatures: .system
        )
    }

    init(
        home: URL,
        systemLibrary: URL,
        ownIdentifier: String,
        isVisible: @escaping @Sendable (URL) -> Bool,
        isKnownApp: @escaping @Sendable (String) -> Bool,
        signatures: SignatureReader
    ) {
        self.home = home
        self.systemLibrary = systemLibrary
        self.ownIdentifier = ownIdentifier.lowercased()
        self.isVisible = isVisible
        self.isKnownApp = isKnownApp
        self.signatures = signatures
    }

    public func footprints(of apps: [InstalledApp]) async -> [AppFootprint] {
        let index = LibraryIndex(home: home, systemLibrary: systemLibrary)
        let matcher = LeftoverMatcher(apps: apps)
        var claims = Array(repeating: [Claim](), count: apps.count)
        for entry in index.entries where !isProtected(entry) && isVisible(entry.url) {
            guard let owners = matcher.owners(of: entry), !owners.apps.contains(where: { isProtected(apps[$0]) }) else { continue }
            for app in owners.apps where !entry.location.needsAdministrator || isVerified(entry, for: apps[app]) {
                claims[app].append(Claim(entry: entry, isShared: owners.isShared, isExact: owners.isExact))
            }
        }
        let removable = apps.indices.filter { !isProtected(apps[$0]) }
        let urls = removable.map { apps[$0].url } + removable.flatMap { claims[$0].map(\.entry.url) }
        let sizes = await measurer.measure(Array(Set(urls)))
        return removable.map { index in
            AppFootprint(app: apps[index], appSize: sizes[apps[index].url]?.size ?? 0, leftovers: Self.leftovers(claims[index], sizes: sizes))
        }
    }

    public func orphans(installed apps: [InstalledApp]) async -> [OrphanGroup] {
        let index = LibraryIndex(home: home, systemLibrary: systemLibrary, locations: LibraryLocation.allCases.filter(\.isOrphanSource))
        let matcher = LeftoverMatcher(apps: apps)
        let entries = index.entries.filter { entry in
            guard
                let identifier = entry.identifier,
                LibraryIndex.isReverseDomain(identifier, minimumComponents: 3),
                !isProtected(entry),
                matcher.owners(of: entry) == nil,
                !isKnown(identifier),
                isVisible(entry.url)
            else { return false }
            return true
        }
        var groups: [String: [LibraryEntry]] = [:]
        for entry in entries.sorted(by: { ($0.identifier ?? "").count < ($1.identifier ?? "").count }) {
            let identifier = entry.identifier ?? ""
            let key = groups.keys.first { identifier == $0 || identifier.hasPrefix($0 + ".") } ?? identifier
            groups[key, default: []].append(entry)
        }
        let sizes = await measurer.measure(entries.map(\.url))
        return groups.values.map { entries in
            OrphanGroup(
                bundleIdentifier: entries.first?.displayIdentifier ?? "",
                leftovers: Self.leftovers(entries.map { Claim(entry: $0, isShared: false, isExact: false) }, sizes: sizes)
            )
        }
        .filter { !$0.leftovers.isEmpty }
        .sorted { $0.totalSize > $1.totalSize }
    }

    private func isProtected(_ entry: LibraryEntry) -> Bool {
        guard let identifier = entry.identifier else { return false }
        return AppleIdentifier.matches(identifier) || identifier == ownIdentifier || identifier.hasPrefix(ownIdentifier + ".")
    }

    private func isProtected(_ app: InstalledApp) -> Bool {
        app.isApple || app.bundleIdentifier?.lowercased() == ownIdentifier
    }

    private func isVerified(_ entry: LibraryEntry, for app: InstalledApp) -> Bool {
        guard let team = app.teamIdentifier else { return false }
        if let program = entry.program {
            let bundle = app.url.path(percentEncoded: false).lowercased()
            if program.hasPrefix(bundle.hasSuffix("/") ? bundle : bundle + "/") {
                return true
            }
            return signatures.team(of: URL(filePath: program)) == team
        }
        return signatures.team(of: entry.url) == team
    }

    private func isKnown(_ identifier: String) -> Bool {
        let components = identifier.split(separator: ".")
        guard components.count >= 3 else { return false }
        return (3...components.count).reversed().contains { count in
            isKnownApp(components.prefix(count).joined(separator: "."))
        }
    }

    private static func leftovers(_ claims: [Claim], sizes: [URL: Measurement]) -> [Leftover] {
        claims.compactMap { claim in
            guard let measurement = sizes[claim.entry.url], measurement.isComplete, measurement.size > 0 else { return nil }
            return Leftover(
                url: claim.entry.url, size: measurement.size, location: claim.entry.location,
                isShared: claim.isShared, isExactMatch: claim.isExact
            )
        }
        .sorted { ($0.location, $1.size) < ($1.location, $0.size) }
    }
}
