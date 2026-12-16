import Foundation
import SystemTools

struct HomebrewSource: Sendable {
    static let feed = URL(string: "https://formulae.brew.sh/api/cask.json")
    private static let freshness: TimeInterval = 86_400

    private struct Cask: Decodable {
        struct Name: Decodable {
            let value: String?

            init(from decoder: any Decoder) throws {
                value = try? decoder.singleValueContainer().decode(String.self)
            }
        }

        struct Artifact: Decodable {
            let app: [Name]?
        }

        let token: String?
        let version: String
        let url: String
        let sha256: String?
        let homepage: String?
        let artifacts: [Artifact]
    }

    private struct State: Codable {
        let checked: Date
        let etag: String?
    }

    private struct Entry: Codable {
        let token: String?
        let version: String
        let url: String
        let sha256: String?
        let homepage: String?
    }

    let cacheFolder: URL
    let fetcher: any UpdateFetching
    var caskrooms = ["/opt/homebrew/Caskroom", "/usr/local/Caskroom"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    func releases(forAppNames names: Set<String>, now: Date = .now) async -> [String: Release] {
        guard !names.isEmpty, let index = await index(now: now) else { return [:] }
        return Dictionary(uniqueKeysWithValues: names.compactMap { name in
            index[name].map { (name, release(of: $0)) }
        })
    }

    private func release(of entry: Entry) -> Release {
        var package: UpdatePackage?
        let isManagedByBrew = entry.token.map { token in
            caskrooms.contains { FolderListing.exists($0.appending(path: token)) }
        } ?? false
        if !isManagedByBrew, let url = URL.web(entry.url), UpdatePackage.isInstallable(url), let digest = entry.sha256, digest != "no_check" {
            package = UpdatePackage(url: url, checksum: .sha256(digest))
        }
        let version = entry.version.split(separator: ",").first.map(String.init) ?? entry.version
        return Release(version: version, package: package, page: URL.web(entry.homepage))
    }

    private static func entries(of data: Data) -> [String: Entry]? {
        guard let casks = try? JSONDecoder().decode([Cask].self, from: data) else { return nil }
        var entries: [String: Entry] = [:]
        var ambiguous: Set<String> = []
        for cask in casks where cask.version != "latest" {
            for name in cask.artifacts.flatMap({ $0.app ?? [] }).compactMap(\.value) {
                if entries[name] != nil {
                    ambiguous.insert(name)
                }
                entries[name] = Entry(token: cask.token, version: cask.version, url: cask.url, sha256: cask.sha256, homepage: cask.homepage)
            }
        }
        return entries.filter { !ambiguous.contains($0.key) }
    }

    private func index(now: Date) async -> [String: Entry]? {
        let file = cacheFolder.appending(path: "cask-index.json")
        let stateFile = cacheFolder.appending(path: "cask-state.json")
        let cached = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) }
        let state = (try? Data(contentsOf: stateFile)).flatMap { try? JSONDecoder().decode(State.self, from: $0) }
        if let cached, let state, now.timeIntervalSince(state.checked) < Self.freshness {
            return cached
        }
        guard let feed = Self.feed, let fetched = try? await fetcher.fetch(feed, etag: cached == nil ? nil : state?.etag) else {
            if cached != nil {
                save(State(checked: now, etag: state?.etag), to: stateFile)
            }
            return cached
        }
        var index = cached
        if let data = fetched.data {
            guard let entries = Self.entries(of: data) else { return cached }
            index = entries
        }
        try? FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
        if fetched.data != nil {
            try? JSONEncoder().encode(index).write(to: file, options: .atomic)
        }
        save(State(checked: now, etag: fetched.etag), to: stateFile)
        return index
    }

    private func save(_ state: State, to file: URL) {
        try? JSONEncoder().encode(state).write(to: file, options: .atomic)
    }
}
