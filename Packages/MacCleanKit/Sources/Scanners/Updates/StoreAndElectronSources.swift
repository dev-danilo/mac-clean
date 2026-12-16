import Foundation
import SystemTools

enum AppStoreSource {
    private struct Response: Decodable {
        struct Result: Decodable {
            let version: String
            let trackViewUrl: String?
        }

        let results: [Result]
    }

    static func url(bundleIdentifier: String, country: String) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")
        components?.queryItems = [
            URLQueryItem(name: "bundleId", value: bundleIdentifier),
            URLQueryItem(name: "entity", value: "macSoftware"),
            URLQueryItem(name: "country", value: country)
        ]
        return components?.url
    }

    static func release(from data: Data) -> Release? {
        guard let result = (try? JSONDecoder().decode(Response.self, from: data))?.results.first else { return nil }
        let page = URL.web(result.trackViewUrl)
        return Release(version: result.version, notes: page, page: page)
    }
}

enum ElectronSource {
    private struct GitHubRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let digest: String?
        }

        let tag_name: String
        let html_url: String?
        let assets: [Asset]
    }

    static func feed(for settings: [String: String]) -> URL? {
        switch settings["provider"] {
        case "github":
            guard let owner = settings["owner"], let repository = settings["repo"],
                  [owner, repository].allSatisfy({ $0.allSatisfy { $0.isLetter || $0.isNumber || "-_.".contains($0) } })
            else { return nil }
            return URL.web("https://api.github.com/repos/\(owner)/\(repository)/releases/latest")
        case "generic":
            return URL.web(settings["url"])?.appending(path: "latest-mac.yml")
        default:
            return nil
        }
    }

    static func release(from data: Data, settings: [String: String]) -> Release? {
        settings["provider"] == "github" ? gitHubRelease(from: data) : genericRelease(from: data, settings: settings)
    }

    static func settings(from text: String) -> [String: String] {
        var values: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) where line.first?.isWhitespace == false {
            guard let (key, value) = pair(line) else { continue }
            values[key] = value
        }
        return values
    }

    private static func pair(_ line: some StringProtocol) -> (String, String)? {
        let fields = line.split(separator: ":", maxSplits: 1)
        guard fields.count == 2 else { return nil }
        let value = fields[1].trimmingCharacters(in: CharacterSet(charactersIn: " \t'\""))
        return (fields[0].trimmingCharacters(in: CharacterSet(charactersIn: " \t-")), value)
    }

    private static func gitHubRelease(from data: Data) -> Release? {
        guard let release = try? JSONDecoder().decode(GitHubRelease.self, from: data) else { return nil }
        let assets = release.assets.filter { asset in
            let name = asset.name.lowercased()
            let isArchive = name.hasSuffix(".dmg") || name.hasSuffix(".zip") && (name.contains("mac") || name.contains("darwin"))
            return isArchive && !name.contains("x64") && !name.contains("x86") && !name.contains("intel")
        }
        let asset = assets.first { $0.name.lowercased().contains("arm64") || $0.name.lowercased().contains("universal") }
            ?? assets.first
        var package: UpdatePackage?
        if let asset, let url = URL.web(asset.browser_download_url), UpdatePackage.isInstallable(url) {
            let digest = asset.digest.flatMap { $0.hasPrefix("sha256:") ? UpdatePackage.Checksum.sha256(String($0.dropFirst(7))) : nil }
            package = UpdatePackage(url: url, checksum: digest)
        }
        let page = URL.web(release.html_url)
        let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
        return Release(version: version, package: package, notes: page, page: page)
    }

    private static func genericRelease(from data: Data, settings: [String: String]) -> Release? {
        let text = String(decoding: data, as: UTF8.self)
        guard let version = Self.settings(from: text)["version"], let base = URL.web(settings["url"]) else { return nil }
        var files: [(url: String, sha512: String?)] = []
        for line in text.split(whereSeparator: \.isNewline) where line.first?.isWhitespace == true {
            guard let (key, value) = pair(line) else { continue }
            if key == "url" {
                files.append((value, nil))
            } else if key == "sha512", !files.isEmpty {
                files[files.count - 1].sha512 = value
            }
        }
        let usable = files.filter { !$0.url.contains("x64") }
        let file = usable.first { $0.url.contains("arm64") || $0.url.contains("universal") } ?? usable.first
        var package: UpdatePackage?
        if let file {
            let url = URL.web(file.url) ?? base.appending(path: file.url)
            if UpdatePackage.isInstallable(url) {
                package = UpdatePackage(url: url, checksum: file.sha512.map { .sha512($0) })
            }
        }
        return Release(version: version, package: package, page: base)
    }
}
