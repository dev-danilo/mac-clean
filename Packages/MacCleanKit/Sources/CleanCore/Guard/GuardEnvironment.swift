import Darwin
import Foundation

public struct GuardEnvironment: Sendable {
    public var homeDirectory: URL
    public var usersDirectory: URL
    public var appBundle: URL
    public var bundleIdentifier: String
    public var temporaryDirectories: [URL]

    public init(
        homeDirectory: URL,
        usersDirectory: URL,
        appBundle: URL,
        bundleIdentifier: String,
        temporaryDirectories: [URL]
    ) {
        self.homeDirectory = homeDirectory
        self.usersDirectory = usersDirectory
        self.appBundle = appBundle
        self.bundleIdentifier = bundleIdentifier
        self.temporaryDirectories = temporaryDirectories
    }

    public static func current(appBundle: URL, bundleIdentifier: String) -> GuardEnvironment {
        GuardEnvironment(
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            usersDirectory: URL(filePath: "/Users", directoryHint: .isDirectory),
            appBundle: appBundle,
            bundleIdentifier: bundleIdentifier,
            temporaryDirectories: [_CS_DARWIN_USER_TEMP_DIR, _CS_DARWIN_USER_CACHE_DIR].compactMap(userDirectory)
        )
    }

    private static func userDirectory(_ name: Int32) -> URL? {
        let length = confstr(name, nil, 0)
        guard length > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: length)
        guard confstr(name, &buffer, length) > 0 else { return nil }
        let path = String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
        return URL(filePath: path, directoryHint: .isDirectory)
    }
}
