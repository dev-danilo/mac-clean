import Foundation

enum GuardRuleBook {
    private static let userFolders = [
        "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", "Public", "Applications", ".Trash"
    ]

    private static let appleCaches = [
        "CloudKit", "com.apple.bird", "com.apple.akd", "com.apple.HomeKit", "com.apple.homed", "com.apple.cloudd"
    ]

    private static let systemLibraryTrees = [
        "Apple", "Application Support/Apple", "Security", "SystemExtensions", "Extensions"
    ]

    private static let timeMachineMounts = [
        "/Volumes/.timemachine", "/Volumes/com.apple.TimeMachine.localsnapshots"
    ]

    static func rules(for environment: GuardEnvironment) -> [GuardRule] {
        let home = environment.homeDirectory
        let library = home.appending(path: "Library")
        let containers = library.appending(path: "Containers")
        let mailContainer = containers.appending(path: "com.apple.mail")
        let identifier = environment.bundleIdentifier

        let ownApp = [
            rule(environment.appBundle, .ownApp),
            rule(library.appending(path: "Application Support/\(identifier)"), .ownApp),
            rule(library.appending(path: "Caches/\(identifier)"), .ownApp),
            rule(library.appending(path: "Preferences/\(identifier).plist"), .ownApp, .folder)
        ]

        let personalData = [
            rule(library.appending(path: "Keychains"), .keychains),
            rule(URL(filePath: "/Library/Keychains"), .keychains),
            rule(library.appending(path: "Mail"), .mail),
            rule(mailContainer, .mail, tree(except: [mailContainer.appending(path: "Data/Library/Mail Downloads")])),
            rule(library.appending(path: "Group Containers/group.com.apple.mail"), .mail),
            rule(library.appending(path: "Messages"), .messages),
            rule(containers.appending(path: "com.apple.MobileSMS"), .messages),
            rule(containers.appending(path: "com.apple.iChat"), .messages),
            rule(library.appending(path: "Photos"), .photos),
            rule(containers.appending(path: "com.apple.Photos"), .photos),
            rule(home.appending(path: "Pictures/Photos Library.photoslibrary"), .photos),
            rule(library.appending(path: "Mobile Documents"), .iCloudDrive),
            rule(library.appending(path: "Application Support/CloudDocs"), .iCloudDrive),
            rule(library.appending(path: "CloudStorage"), .cloudStorage)
        ]

        let caches = appleCaches.map { rule(library.appending(path: "Caches/\($0)"), .appleCache) }

        let homeFolders = [rule(home, .userFolder, .folder)]
            + userFolders.map { rule(home.appending(path: $0), .userFolder, .folder) }
            + [rule(library, .userFolder, .folderAndChildren)]

        let timeMachine = timeMachineMounts.map { rule(URL(filePath: $0), .timeMachine) }

        let system = [
            rule(URL(filePath: "/Library"), .system, .folderAndChildren),
            rule(URL(filePath: "/Applications"), .system, .folder),
            rule(URL(filePath: "/Applications/Utilities"), .system, .folder),
            rule(URL(filePath: "/Volumes"), .system, .folder)
        ] + systemLibraryTrees.map { rule(URL(filePath: "/Library/\($0)"), .system) }

        let otherUsers = [rule(environment.usersDirectory, .otherUser, tree(except: [home]))]

        let rootExceptions = [
            URL(filePath: "/Applications"), URL(filePath: "/Library"), URL(filePath: "/Volumes"), environment.usersDirectory
        ] + environment.temporaryDirectories
        let root = [rule(URL(filePath: "/"), .system, tree(except: rootExceptions))]

        return ownApp + personalData + caches + homeFolders + timeMachine + system + otherUsers + root
    }

    private static func rule(_ url: URL, _ reason: GuardReason, _ scope: GuardRule.Scope = .tree(except: [])) -> GuardRule {
        GuardRule(target: normalized(url), scope: scope, reason: reason)
    }

    private static func tree(except urls: [URL]) -> GuardRule.Scope {
        .tree(except: urls.map(normalized))
    }

    private static func normalized(_ url: URL) -> NormalizedPath {
        NormalizedPath(resolving: url) ?? NormalizedPath(url.standardizedFileURL.path(percentEncoded: false))
    }
}
