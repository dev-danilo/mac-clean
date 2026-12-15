import Foundation

struct BundleInfo {
    static let maximumSize = 4 << 20

    let values: [String: Any]

    init?(bundle url: URL) {
        guard let values = Self.propertyList(at: url.appending(path: "Contents/Info.plist")) else { return nil }
        self.values = values
    }

    static func propertyList(at url: URL) -> [String: Any]? {
        guard
            let attributes = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
            attributes.isRegularFile == true, (attributes.fileSize ?? .max) <= maximumSize,
            let data = try? Data(contentsOf: url),
            let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return values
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
