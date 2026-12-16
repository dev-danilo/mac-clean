import Foundation

enum GuardRuleBook {
    private static let userFolders = [
        "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", "Public", "Applications", ".Trash"
    ]

    private static let appleServiceData = NameMatcher(
        names: ["CloudKit", "homed"],
        prefixes: ["com.apple.", "group.com.apple."],
        fragments: ["cloud", "bird", "akd", "keychain", "home", "findmy"]
    )

    private static let systemLibraryTrees = [
        "Apple", "Application Support/Apple", "Security", "SystemExtensions", "Extensions"
    ]

    private static let timeMachineMounts = [
        "/Volumes/.timemachine", "/Volumes/com.apple.TimeMachine.localsnapshots"
    ]

    static func rules(for environment: GuardEnvironment) -> [GuardRule] {
        let home = environment.homeDirectory
        let library = home.appending(path: "Library")
        let identifier = environment.bundleIdentifier

        let ownApp = [
            rule(environment.appBundle, .ownApp),
            rule(URL(filePath: "/Library/Application Support/MacClean"), .ownApp),
            rule(library.appending(path: "Application Support/\(identifier)"), .ownApp),
            rule(library.appending(path: "Caches/\(identifier)"), .ownApp),
            rule(library.appending(path: "Preferences/\(identifier).plist"), .ownApp, .folder),
            rule(library.appending(path: "Saved Application State/\(identifier).savedState"), .ownApp),
            rule(library.appending(path: "HTTPStorages/\(identifier)"), .ownApp),
            rule(library.appending(path: "WebKit/\(identifier)"), .ownApp),
            rule(library.appending(path: "Containers/\(identifier)"), .ownApp),
            rule(library.appending(path: "Logs/\(identifier)"), .ownApp)
        ]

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

        return ownApp + dataRules(home: home, temporaryDirectories: environment.temporaryDirectories) + homeFolders + timeMachine + system + otherUsers + root
    }

    static func dataRules(home: URL, temporaryDirectories: [URL] = []) -> [GuardRule] {
        let library = home.appending(path: "Library")
        let containers = library.appending(path: "Containers")
        let mailContainer = containers.appending(path: "com.apple.mail")

        let personalData = [
            rule(library.appending(path: "Keychains"), .keychains),
            rule(URL(filePath: "/Library/Keychains"), .keychains),
            rule(library.appending(path: "Mail"), .mail),
            rule(mailContainer, .mail, tree(except: [mailContainer.appending(path: "Data/Library/Mail Downloads")])),
            rule(library.appending(path: "Group Containers/group.com.apple.mail"), .mail),
            rule(library.appending(path: "Group Containers/com.apple.MailPersonaStorage"), .mail),
            rule(library.appending(path: "Messages"), .messages),
            rule(library.appending(path: "Group Containers/com.apple.messages"), .messages),
            rule(library.appending(path: "Group Containers/group.com.apple.messages"), .messages),
            rule(containers.appending(path: "com.apple.MobileSMS"), .messages),
            rule(containers.appending(path: "com.apple.iChat"), .messages),
            rule(library.appending(path: "Photos"), .photos),
            rule(containers.appending(path: "com.apple.Photos"), .photos),
            rule(home.appending(path: "Pictures/Photos Library.photoslibrary"), .photos),
            rule(library.appending(path: "Mobile Documents"), .iCloudDrive),
            rule(library.appending(path: "Application Support/CloudDocs"), .iCloudDrive),
            rule(library.appending(path: "CloudStorage"), .cloudStorage)
        ]
        let linkedData = [
            ("Keychains", GuardReason.keychains), ("Mail", .mail), ("Messages", .messages), ("Photos", .photos),
            ("Mobile Documents", .iCloudDrive), ("CloudStorage", .cloudStorage)
        ].compactMap { name, reason in
            PathNormalizer.normalize(library.appending(path: name))?.linkTarget.map {
                GuardRule(target: $0, scope: .tree(except: []), reason: reason)
            }
        }

        let serviceRoots = ["Caches", "Containers", "Group Containers", "Application Support"].map { library.appending(path: $0) }
            + temporaryDirectories
        let caches = [rule(library.appending(path: "HomeKit"), .appleCache)]
            + serviceRoots.map { rule($0, .appleCache, .childrenNamed(appleServiceData)) }

        return personalData + linkedData + caches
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
