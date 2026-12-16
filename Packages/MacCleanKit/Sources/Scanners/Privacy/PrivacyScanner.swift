import Foundation
import SystemTools

public struct PrivacyItem: Hashable, Identifiable, Sendable {
    public let browser: Browser
    public let profile: String
    public let profileName: String
    public let kind: PrivacyKind
    public let urls: [URL]
    public let size: UInt64

    public var id: String {
        [browser.rawValue, profile, kind.rawValue].joined(separator: "/")
    }
}

public struct PrivacyScanner: Sendable {
    private let home: URL
    private let isVisible: @Sendable (URL) -> Bool

    public init(home: URL, isVisible: @escaping @Sendable (URL) -> Bool = { _ in true }) {
        self.home = home
        self.isVisible = isVisible
    }

    public var safariIsUnreadable: Bool {
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: home.appending(path: "Library/Safari").path(percentEncoded: false))
            return false
        } catch CocoaError.fileReadNoSuchFile {
            return false
        } catch {
            return true
        }
    }

    @concurrent
    public func scan() async -> [PrivacyItem] {
        var items: [PrivacyItem] = []
        let measurer = ItemMeasurer()
        for candidate in Browser.allCases.flatMap(candidates) {
            let urls = candidate.urls.filter { FolderListing.exists($0) && isVisible($0) }
            guard !urls.isEmpty else { continue }
            let size = await measurer.measure(urls).values.reduce(UInt64(0)) { $0 &+ $1.size }
            items.append(PrivacyItem(
                browser: candidate.browser, profile: candidate.profile, profileName: candidate.profileName,
                kind: candidate.kind, urls: urls, size: size
            ))
        }
        return items
    }

    private struct Candidate {
        let browser: Browser
        let profile: String
        let profileName: String
        let kind: PrivacyKind
        let urls: [URL]
    }

    private func candidates(_ browser: Browser) -> [Candidate] {
        switch browser {
        case .safari:
            zip(PrivacyKind.allCases, [PrivacyPaths.safariHistory, PrivacyPaths.safariCookies, PrivacyPaths.safariCache]).map { kind, paths in
                Candidate(
                    browser: browser, profile: "default", profileName: "", kind: kind,
                    urls: paths.map { PrivacyPaths.url($0, in: home) }
                )
            }
        case .firefox:
            firefoxCandidates()
        case .chrome, .arc, .brave, .edge:
            chromiumCandidates(browser)
        }
    }

    private func firefoxCandidates() -> [Candidate] {
        let profiles = home.appending(path: "Library/Application Support/Firefox/Profiles")
        return FolderListing.folders(in: profiles).flatMap { profile in
            let name = profile.name.split(separator: ".", maxSplits: 1).last.map(String.init) ?? profile.name
            let urls: [[URL]] = [
                ([PrivacyPaths.firefoxHistory] + PrivacyPaths.firefoxIcons).map { profile.url.appending(path: $0) },
                PrivacyPaths.firefoxCookies.map { profile.url.appending(path: $0) },
                [home.appending(path: "Library/Caches/Firefox/Profiles/\(profile.name)/cache2")]
            ]
            return zip(PrivacyKind.allCases, urls).map { kind, urls in
                Candidate(browser: .firefox, profile: profile.name, profileName: name, kind: kind, urls: urls)
            }
        }
    }

    private func chromiumCandidates(_ browser: Browser) -> [Candidate] {
        guard let path = browser.chromiumSupportPath else { return [] }
        let base = home.appending(path: "Library/Application Support/\(path)")
        let caches = home.appending(path: "Library/Caches/\(path)")
        let names = Self.profileNames(in: base)
        return FolderListing.folders(in: base)
            .filter { $0.name == "Default" || $0.name.hasPrefix("Profile ") }
            .flatMap { profile in
                let urls: [[URL]] = [
                    PrivacyPaths.chromiumHistory.map { profile.url.appending(path: $0) },
                    PrivacyPaths.chromiumCookies.map { profile.url.appending(path: $0) },
                    PrivacyPaths.chromiumCache.map { profile.url.appending(path: $0) }
                        + [caches.appending(path: "\(profile.name)/Cache"), caches.appending(path: "\(profile.name)/Code Cache")]
                ]
                return zip(PrivacyKind.allCases, urls).map { kind, urls in
                    Candidate(
                        browser: browser, profile: profile.name, profileName: names[profile.name] ?? profile.name,
                        kind: kind, urls: urls
                    )
                }
            }
    }

    private static func profileNames(in base: URL) -> [String: String] {
        guard
            let data = try? Data(contentsOf: base.appending(path: "Local State")),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let cache = (root["profile"] as? [String: Any])?["info_cache"] as? [String: [String: Any]]
        else { return [:] }
        return cache.compactMapValues { $0["name"] as? String }
    }
}
