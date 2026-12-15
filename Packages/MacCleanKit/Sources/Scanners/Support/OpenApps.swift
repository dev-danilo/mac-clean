import AppKit
import Foundation

public struct OpenApps: Sendable {
    public static let none = OpenApps([])

    private let apps: [RunningApp]

    public init(_ apps: [RunningApp]) {
        self.apps = apps
    }

    @MainActor
    public static func current() -> OpenApps {
        OpenApps(NSWorkspace.shared.runningApplications.map { app in
            RunningApp(bundleIdentifier: app.bundleIdentifier, name: app.localizedName, bundleURL: app.bundleURL)
        })
    }

    public func app(withBundleIdentifier identifier: String) -> RunningApp? {
        let key = identifier.lowercased()
        return apps.first { $0.bundleIdentifier?.lowercased() == key }
    }

    func owner(ofItemNamed name: String) -> RunningApp? {
        let key = name.lowercased()
        let compactKey = Self.compact(name)
        return apps.first { app in
            if let identifier = app.bundleIdentifier?.lowercased(), key == identifier || key.hasPrefix(identifier + ".") {
                return true
            }
            if app.name.map({ $0.lowercased() == key }) ?? false {
                return true
            }
            return Self.vendor(of: app).map { compactKey.hasPrefix($0) } ?? false
        }
    }

    private static func vendor(of app: RunningApp) -> String? {
        guard let identifier = app.bundleIdentifier else { return nil }
        let components = identifier.lowercased().split(separator: ".")
        guard components.count >= 3 else { return nil }
        let vendor = compact(String(components[1]))
        return vendor.count >= 4 && vendor != "apple" ? vendor : nil
    }

    private static func compact(_ text: String) -> String {
        String(text.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(Character.init))
    }
}
