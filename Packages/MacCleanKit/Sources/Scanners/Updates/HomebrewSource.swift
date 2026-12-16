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

    let cacheFolder: URL
    let fetcher: any UpdateFetching

    func releases(forAppNames names: Set<String>, now: Date = .now) async -> [String: Release] {
        guard !names.isEmpty, let data = await catalog(now: now),
              let casks = try? JSONDecoder().decode([Cask].self, from: data)
        else { return [:] }
        var releases: [String: Release] = [:]
        var ambiguous: Set<String> = []
        for cask in casks where cask.version != "latest" {
            for name in cask.artifacts.flatMap({ $0.app ?? [] }).compactMap(\.value) where names.contains(name) {
                if releases[name] != nil {
                    ambiguous.insert(name)
                }
                releases[name] = Self.release(of: cask)
            }
        }
        return releases.filter { !ambiguous.contains($0.key) }
    }

    private static func release(of cask: Cask) -> Release {
        var package: UpdatePackage?
        if let url = URL.web(cask.url), UpdatePackage.isInstallable(url), let digest = cask.sha256, digest != "no_check" {
            package = UpdatePackage(url: url, checksum: .sha256(digest))
        }
        let version = cask.version.split(separator: ",").first.map(String.init) ?? cask.version
        return Release(version: version, package: package, page: URL.web(cask.homepage))
    }

    private func catalog(now: Date) async -> Data? {
        let file = cacheFolder.appending(path: "casks.json")
        let stateFile = cacheFolder.appending(path: "casks-state.json")
        let cached = try? Data(contentsOf: file, options: .mappedIfSafe)
        let state = (try? Data(contentsOf: stateFile)).flatMap { try? JSONDecoder().decode(State.self, from: $0) }
        if let cached, let state, now.timeIntervalSince(state.checked) < Self.freshness {
            return cached
        }
        guard let feed = Self.feed, let fetched = try? await fetcher.fetch(feed, etag: cached == nil ? nil : state?.etag) else {
            return cached
        }
        try? FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
        if let data = fetched.data {
            try? data.write(to: file, options: .atomic)
        }
        try? JSONEncoder().encode(State(checked: now, etag: fetched.etag)).write(to: stateFile, options: .atomic)
        return fetched.data ?? cached
    }
}
