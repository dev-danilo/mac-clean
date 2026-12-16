import Darwin
import Foundation

public struct StartupLocations: Sendable {
    public let home: URL
    public let localLibrary: URL
    public let userStorage: URL
    public let systemStorage: URL
    public let userID: uid_t
    public let systemOwner: uid_t

    public init(
        home: URL,
        localLibrary: URL,
        userStorage: URL,
        systemStorage: URL,
        userID: uid_t = getuid(),
        systemOwner: uid_t = 0
    ) {
        self.home = home
        self.localLibrary = localLibrary
        self.userStorage = userStorage
        self.systemStorage = systemStorage
        self.userID = userID
        self.systemOwner = systemOwner
    }

    public static func standard(supportFolder: URL) -> StartupLocations {
        StartupLocations(
            home: URL.homeDirectory,
            localLibrary: URL(filePath: "/Library", directoryHint: .isDirectory),
            userStorage: supportFolder.appending(path: "DisabledStartup", directoryHint: .isDirectory),
            systemStorage: URL(filePath: "/Library/Application Support/MacClean/DisabledStartup", directoryHint: .isDirectory)
        )
    }

    public func folder(_ folder: StartupFolder) -> URL {
        let library = folder == .userAgents ? home.appending(path: "Library", directoryHint: .isDirectory) : localLibrary
        return library.appending(path: folder.directoryName, directoryHint: .isDirectory)
    }

    public func parkingFolder(_ folder: StartupFolder, wasLoaded: Bool) -> URL {
        (folder.needsAdministrator ? systemStorage : userStorage)
            .appending(path: wasLoaded ? "loaded" : "idle", directoryHint: .isDirectory)
            .appending(path: folder.directoryName, directoryHint: .isDirectory)
    }

    public func domain(_ folder: StartupFolder) -> String {
        folder == .localDaemons ? "system" : "gui/\(userID)"
    }
}
