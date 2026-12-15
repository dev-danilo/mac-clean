import Foundation

struct BundleInfo {
    let values: [String: Any]

    init?(bundle url: URL) {
        guard
            let data = try? Data(contentsOf: url.appending(path: "Contents/Info.plist")),
            let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        self.values = values
    }

    func string(_ key: String) -> String? {
        (values[key] as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    var bundleIdentifier: String? {
        string("CFBundleIdentifier")
    }

    var version: String? {
        string("CFBundleShortVersionString") ?? string("CFBundleVersion")
    }
}
