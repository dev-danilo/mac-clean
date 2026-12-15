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
    }

    private let exact: [String: [Int]]
    private let helpers: [String: [Int]]
    private let prefixes: [Key]
    private let names: [String: [Int]]
    private let teams: [String: [Int]]
    private let bundlePaths: [(path: String, app: Int)]

    init(apps: [InstalledApp]) {
        var exact: [String: [Int]] = [:]
        var helpers: [String: [Int]] = [:]
        var prefixes: [Key] = []
        var names: [String: [Int]] = [:]
        var teams: [String: [Int]] = [:]
        for (index, app) in apps.enumerated() {
            if let identifier = app.bundleIdentifier?.lowercased() {
                exact[identifier, default: []].append(index)
                if identifier.split(separator: ".").count >= 3 {
                    prefixes.append(Key(identifier: identifier, app: index))
                }
            }
            for helper in app.privilegedHelpers {
                helpers[helper.lowercased(), default: []].append(index)
            }
            for name in Set([app.name.lowercased(), app.url.deletingPathExtension().lastPathComponent.lowercased()]) {
                names[name, default: []].append(index)
            }
            if let team = app.teamIdentifier {
                teams[team, default: []].append(index)
            }
        }
        self.exact = exact
        self.helpers = helpers
        self.prefixes = prefixes.sorted { $0.identifier.count > $1.identifier.count }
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
            var apps = identifier.flatMap { match($0) }?.apps ?? []
            if let team = LibraryIndex.team(of: entry) {
                apps += teams[team] ?? []
            }
            return apps.isEmpty ? nil : Owners(apps: Array(Set(apps)).sorted(), isShared: true, isExact: false)
        }
        if let identifier, let match = match(identifier, administrator: entry.location.needsAdministrator) {
            return Owners(apps: match.apps, isShared: match.apps.count > 1, isExact: (match.isExact || entry.location.isBundle) && match.apps.count == 1)
        }
        if entry.location.matchesByName, let apps = names[entry.nameKey], apps.count == 1 {
            return Owners(apps: apps, isShared: false, isExact: false)
        }
        return nil
    }

    private func match(_ identifier: String, administrator: Bool = false) -> (apps: [Int], isExact: Bool)? {
        var owners = exact[identifier] ?? []
        if administrator {
            owners += helpers[identifier] ?? []
        }
        if !owners.isEmpty {
            return (Array(Set(owners)).sorted(), true)
        }
        for key in prefixes where identifier.hasPrefix(key.identifier + ".") {
            return ([key.app], false)
        }
        return nil
    }
}
