import Foundation

struct InstallerMatcher {
    private static let suffixTokens = [
        "applesilicon", "universal", "installer", "aarch64", "release", "silicon", "install", "latest", "stable",
        "darwin", "x8664", "arm64", "macos", "intel", "setup", "apple", "build", "beta", "x64", "x86", "arm",
        "mac", "osx", "dmg", "en", "us", "v", "b"
    ]

    private let apps: [(key: String, name: String)]

    init(apps: [InstalledApp]) {
        var keyed: [String: String] = [:]
        for app in apps where !app.isApple {
            for name in [app.name, app.url.deletingPathExtension().lastPathComponent] {
                let key = Self.key(name)
                if key.count >= 3, keyed[key] == nil {
                    keyed[key] = app.name
                }
            }
        }
        self.apps = keyed.map { ($0.key, $0.value) }.sorted { $0.key.count > $1.key.count }
    }

    func appName(forInstallerNamed fileName: String) -> String? {
        let key = Self.key(URL(filePath: fileName).deletingPathExtension().lastPathComponent)
        return apps.first { app in
            key.hasPrefix(app.key) && Self.isVersionSuffix(key.dropFirst(app.key.count))
        }?.name
    }

    static func key(_ text: String) -> String {
        String(text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }.map(Character.init))
    }

    private static func isVersionSuffix(_ text: Substring) -> Bool {
        var rest = text
        while let first = rest.first {
            if first.isNumber {
                rest = rest.drop(while: \.isNumber)
                continue
            }
            guard let token = suffixTokens.first(where: { rest.hasPrefix($0) }) else { return false }
            rest = rest.dropFirst(token.count)
        }
        return true
    }
}
