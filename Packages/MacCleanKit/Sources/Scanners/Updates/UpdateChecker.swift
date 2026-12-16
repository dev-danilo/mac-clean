import Foundation
import SystemTools

public struct UpdateChecker: Sendable {
    private static let concurrency = 6

    private let fetcher: any UpdateFetching
    private let cache: any CacheStoring
    private let ownIdentifier: String
    private let country: String
    private let system: String

    public init(
        cache: any CacheStoring,
        ownIdentifier: String,
        fetcher: any UpdateFetching = HTTPSFetcher(),
        country: String = Locale.current.region?.identifier ?? "US",
        system: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) {
        self.cache = cache
        self.ownIdentifier = ownIdentifier
        self.fetcher = fetcher
        self.country = country
        self.system = "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"
    }

    @concurrent
    public func updates(for apps: [InstalledApp]) async -> [AppUpdate] {
        let candidates = apps.compactMap(candidate)
        var found: [URL: (Release, UpdateSource)] = [:]
        await withTaskGroup(of: (URL, Release?, UpdateSource).self) { group in
            var remaining = candidates.makeIterator()
            func addNext() {
                guard let next = remaining.next() else { return }
                group.addTask {
                    let (release, source) = await direct(next)
                    return (next.url, release, source)
                }
            }
            for _ in 0..<Self.concurrency {
                addNext()
            }
            for await (url, release, source) in group {
                if let release {
                    found[url] = (release, source)
                }
                addNext()
            }
        }
        let others = candidates.filter { found[$0.url] == nil && !$0.isFromAppStore }
        let casks = await HomebrewSource(cache: cache, fetcher: fetcher)
            .releases(forAppNames: Set(others.map(\.url.lastPathComponent)))
        for candidate in others {
            found[candidate.url] = casks[candidate.url.lastPathComponent].map { ($0, .homebrew) }
        }
        return candidates.compactMap { candidate in
            guard let (release, source) = found[candidate.url], candidate.isOutdated(by: release) else { return nil }
            return AppUpdate(
                app: candidate.url, bundleIdentifier: candidate.bundleIdentifier, name: candidate.name,
                installedVersion: candidate.version, newVersion: release.version, source: source,
                package: candidate.isFromAppStore || (source != .sparkle && candidate.publicKey != nil) ? nil : release.package, notes: release.notes, summary: release.summary, page: release.page
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func candidate(_ app: InstalledApp) -> UpdateCandidate? {
        guard !app.isApple, let identifier = app.bundleIdentifier, identifier != ownIdentifier,
              let info = BundleInfo(bundle: app.url), let version = info.version
        else { return nil }
        let electronFile = app.url.appending(path: "Contents/Resources/app-update.yml")
        let electron = (try? String(contentsOf: electronFile, encoding: .utf8)).map(ElectronSource.settings)
        return UpdateCandidate(
            url: app.url, bundleIdentifier: identifier, name: app.name, version: version,
            build: info.string("CFBundleVersion"),
            isFromAppStore: FolderListing.exists(app.url.appending(path: "Contents/_MASReceipt/receipt")),
            feed: URL.web(info.string("SUFeedURL")), publicKey: info.string("SUPublicEDKey"), electron: electron
        )
    }

    private func direct(_ candidate: UpdateCandidate) async -> (Release?, UpdateSource) {
        if candidate.isFromAppStore {
            guard let url = AppStoreSource.url(bundleIdentifier: candidate.bundleIdentifier, country: country),
                  let data = await data(from: url)
            else { return (nil, .appStore) }
            return (AppStoreSource.release(from: data), .appStore)
        }
        if let feed = candidate.feed, let data = await data(from: feed),
           let release = AppcastParser.latest(in: data, publicKey: candidate.publicKey, system: system) {
            return (release, .sparkle)
        }
        if let settings = candidate.electron, let feed = ElectronSource.feed(for: settings), let data = await data(from: feed),
           let release = ElectronSource.release(from: data, settings: settings) {
            return (release, .electron)
        }
        return (nil, .homebrew)
    }

    private func data(from url: URL) async -> Data? {
        (try? await fetcher.fetch(url, etag: nil))?.data
    }
}
