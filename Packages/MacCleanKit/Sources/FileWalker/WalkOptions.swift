import Foundation

public struct WalkOptions: Sendable {
    public static let defaultPackageExtensions: Set<String> = [
        "app", "bundle", "framework", "plugin", "kext", "xcarchive",
        "photoslibrary", "musiclibrary", "tvlibrary", "pvm", "vmwarevm", "utm"
    ]

    public let staysOnDevice: Bool
    public let packageExtensions: Set<String>
    public let maxConcurrency: Int

    public init(
        staysOnDevice: Bool = true,
        packageExtensions: Set<String> = [],
        maxConcurrency: Int = min(ProcessInfo.processInfo.activeProcessorCount, 6)
    ) {
        self.staysOnDevice = staysOnDevice
        self.packageExtensions = Set(packageExtensions.map { $0.lowercased() })
        self.maxConcurrency = max(maxConcurrency, 1)
    }

    func isPackage(_ name: ArraySlice<UInt8>) -> Bool {
        guard !packageExtensions.isEmpty, let dot = name.lastIndex(of: UInt8(ascii: ".")) else { return false }
        return packageExtensions.contains(String(decoding: name[(dot + 1)...], as: UTF8.self).lowercased())
    }
}
