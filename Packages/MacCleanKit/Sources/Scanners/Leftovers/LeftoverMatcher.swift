import Foundation

struct LeftoverMatcher {
    struct Owners {
        let apps: [Int]
        let isShared: Bool
        let isExact: Bool
    }

    private struct Key {
        let identifier: String
        let app: Int
        let allowsPrefix: Bool
    }

    private let keys: [Key]
    private let names: [String: [Int]]
    private let teams: [String: [Int]]
    private let bundlePaths: [(path: String, app: Int)]

    init(apps: [InstalledApp]) {
        var keys: [Key] = []
        var names: [String: [Int]] = [:]
        var teams: [String: [Int]] = [:]
        for (index, app) in apps.enumerated() {
            if let identifier = app.bundleIdentifier?.lowercased() {
                keys.append(Key(identifier: identifier, app: index, allowsPrefix: identifier.split(separator: ".").count >= 2))
            }
            keys += app.privilegedHelpers.map { Key(identifier: $0.lowercased(), app: index, allowsPrefix: false) }
            for name in Set([app.name.lowercased(), app.url.deletingPathExtension().lastPathComponent.lowercased()]) {
                names[name, default: []].append(index)
            }
            if let team = app.teamIdentifier {
                teams[team, default: []].append(index)
            }
        }
        self.keys = keys.sorted { $0.identifier.count > $1.identifier.count }
        self.names = names
        self.teams = teams
        bundlePaths = apps.enumerated().map { index, app in
            let path = app.url.path(percentEncoded: false).lowercased()
            return (path.hasSuffix("/") ? path : path + "/", index)
        }
    }

    func owners(of entry: LibraryEntry) -> Owners? {
        if let program = entry.program, let owner = bundlePaths.first(where: { program.hasPrefix($0.path) }) {
            return Owners(apps: [owner.app], isShared: false, isExact: true)
        }
        let identifier = entry.location.isBundle ? entry.bundleIdentifier : entry.identifier
        if entry.location == .groupContainers {
            var apps = identifier.flatMap(match).map { [$0.app] } ?? []
            if let team = LibraryIndex.team(of: entry) {
                apps += teams[team] ?? []
            }
            return apps.isEmpty ? nil : Owners(apps: Array(Set(apps)).sorted(), isShared: true, isExact: false)
        }
        if let identifier, let match = match(identifier) {
            return Owners(apps: [match.app], isShared: false, isExact: match.isExact || entry.location.isBundle)
        }
        if entry.location.matchesByName, let apps = names[entry.nameKey], apps.count == 1 {
            return Owners(apps: apps, isShared: false, isExact: false)
        }
        return nil
    }

    private func match(_ identifier: String) -> (app: Int, isExact: Bool)? {
        for key in keys {
            if identifier == key.identifier {
                return (key.app, true)
            }
            if key.allowsPrefix, identifier.hasPrefix(key.identifier + ".") {
                return (key.app, false)
            }
        }
        return nil
    }
}
