import Foundation
import Testing
@testable import CleanCore

@Suite("Path guard")
struct PathGuardTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    @Test("Refuses protected locations in the home folder", arguments: [
        ("Library/Keychains/login.keychain-db", GuardReason.keychains),
        ("Library/Keychains", .keychains),
        ("Library/Mail/V10/INBOX.mbox", .mail),
        ("Library/Containers/com.apple.mail/Data/Library/Mail/V10", .mail),
        ("Library/Containers/com.apple.mail/Data/Library/Mail Downloads", .mail),
        ("Library/Messages/chat.db", .messages),
        ("Library/Containers/com.apple.MobileSMS/Data/x", .messages),
        ("Pictures/Photos Library.photoslibrary/database/Photos.sqlite", .photos),
        ("Desktop/Old.photoslibrary/originals/a.heic", .photos),
        ("Library/Mobile Documents/com~apple~CloudDocs/notes.txt", .iCloudDrive),
        ("Library/CloudStorage/Dropbox/file.txt", .cloudStorage),
        ("Library/Caches/CloudKit/db", .appleCache),
        ("Library/Caches/com.apple.bird/session", .appleCache),
        ("Library/Caches/com.apple.HomeKit", .appleCache),
        ("Library/Application Support/local.macclean/protected-items.json", .ownApp),
        ("Library/Caches/local.macclean/thumbnails", .ownApp),
        ("Library/Preferences/local.macclean.plist", .ownApp),
        ("Library/Saved Application State/local.macclean.savedState", .ownApp),
        ("Library/HTTPStorages/local.macclean", .ownApp),
        ("Library/WebKit/local.macclean", .ownApp),
        ("Library/Containers/local.macclean", .ownApp),
        ("Library/Logs/local.macclean", .ownApp),
        ("Documents", .userFolder),
        ("Downloads", .userFolder),
        (".Trash", .userFolder),
        ("Library", .userFolder),
        ("Library/Caches", .userFolder),
        ("Library/Application Support", .userFolder),
        ("", .userFolder)
    ])
    func refusesProtectedHomeLocations(path: String, reason: GuardReason) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)) == .refused(reason))
    }

    @Test("Allows ordinary items and returns their normalized location", arguments: [
        "Library/Caches/com.example.app/cache.db",
        "Library/Caches/com.example.app",
        "Library/Logs/com.example.app.log",
        "Documents/report.pdf",
        "Downloads/installer.dmg",
        ".Trash/old.zip",
        "Library/Containers/com.apple.mail/Data/Library/Mail Downloads/invoice.pdf"
    ])
    func allowsOrdinaryItems(path: String) {
        let url = sandbox.home(path)
        #expect(sandbox.pathGuard().verdict(for: url).allowedPath == url.path(percentEncoded: false))
    }

    @Test("Refuses folders of other users", arguments: ["Users/other/Library/Caches/x", "Users/other", "Users"])
    func refusesOtherUsers(path: String) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.url(path)) == .refused(.otherUser))
    }

    @Test("Refuses the app itself")
    func refusesOwnBundle() {
        let binary = sandbox.url("Applications/MacClean.app/Contents/MacOS/MacClean")
        #expect(sandbox.pathGuard().verdict(for: binary) == .refused(.ownApp))
    }

    @Test("Refuses system locations", arguments: [
        "/", "/System", "/System/Library/CoreServices/Finder.app", "/usr/bin/true", "/bin", "/etc/hosts",
        "/private/var/db", "/tmp", "/opt", "/Library", "/Library/LaunchDaemons", "/Library/Apple/usr",
        "/Applications", "/Applications/Utilities", "/Volumes", "/System/Volumes/Data/.Spotlight-V100"
    ])
    func refusesSystemLocations(path: String) {
        #expect(sandbox.pathGuard().verdict(for: URL(filePath: path)) == .refused(.system))
    }

    @Test("Refuses the system keychains")
    func refusesSystemKeychains() {
        #expect(sandbox.pathGuard().verdict(for: URL(filePath: "/Library/Keychains/System.keychain")) == .refused(.keychains))
    }

    @Test("Allows third-party items in /Library and /Applications", arguments: [
        "/Library/LaunchDaemons/com.example.helper.plist",
        "/Library/PrivilegedHelperTools/com.example.helper",
        "/Applications/Example.app"
    ])
    func allowsThirdPartySystemItems(path: String) {
        #expect(sandbox.pathGuard().verdict(for: URL(filePath: path)).allowedPath == path)
    }

    @Test("Follows a symbolic link that escapes into a protected folder")
    func symlinkEscapingIntoKeychains() throws {
        let link = try sandbox.makeSymlink(sandbox.home("Library/Caches/escape"), to: sandbox.home("Library/Keychains"))
        #expect(sandbox.pathGuard().verdict(for: link.appending(path: "login.keychain-db")) == .refused(.keychains))
    }

    @Test("Follows a symbolic link that escapes into the system")
    func symlinkEscapingIntoSystem() throws {
        let link = try sandbox.makeSymlink(sandbox.home("Library/Caches/system"), to: URL(filePath: "/System/Library"))
        #expect(sandbox.pathGuard().verdict(for: link.appending(path: "CoreServices")) == .refused(.system))
    }

    @Test("Refuses a link whose target is protected")
    func linkToProtectedTarget() throws {
        let link = try sandbox.makeSymlink(sandbox.home("Library/Caches/escape"), to: sandbox.home("Library/Keychains"))
        #expect(sandbox.pathGuard().verdict(for: link) == .refused(.keychains))
    }

    @Test("Judges a harmless link by its own location")
    func harmlessLink() throws {
        let link = try sandbox.makeSymlink(sandbox.home("Library/Caches/shortcut"), to: sandbox.home("Library/Caches/com.example.app"))
        #expect(sandbox.pathGuard().verdict(for: link).allowedPath == link.path(percentEncoded: false))
    }

    @Test("Resolves dot-dot before judging", arguments: [
        ("Library/Caches/../Keychains/login.keychain-db", GuardReason.keychains),
        ("Library/Caches/com.example.app/../../Keychains", .keychains),
        ("Documents/../Library/Mail/V10", .mail),
        ("Library/Caches/com.example.app/..", .userFolder)
    ])
    func resolvesDotDot(path: String, reason: GuardReason) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)) == .refused(reason))
    }

    @Test("Resolves dot-dot after a symbolic link like the kernel does")
    func dotDotAfterSymlink() throws {
        let link = try sandbox.makeSymlink(sandbox.home("Library/Caches/system"), to: URL(filePath: "/System/Library"))
        #expect(sandbox.pathGuard().verdict(for: link.appending(path: "../Applications")) == .refused(.system))
    }

    @Test("Ignores differences in letter case", arguments: [
        ("library/KEYCHAINS/login.keychain-db", GuardReason.keychains),
        ("LIBRARY/messages/chat.db", .messages),
        ("library/caches/CLOUDKIT", .appleCache),
        ("documents", .userFolder)
    ])
    func ignoresCase(path: String, reason: GuardReason) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)) == .refused(reason))
    }

    @Test("Maps the data volume firmlink before judging")
    func mapsDataVolume() {
        let throughData = URL(filePath: "/System/Volumes/Data" + sandbox.home("Library/Keychains/login.keychain-db").path(percentEncoded: false))
        #expect(sandbox.pathGuard().verdict(for: throughData) == .refused(.keychains))
        let cache = sandbox.home("Library/Caches/com.example.app/cache.db")
        let cacheThroughData = URL(filePath: "/System/Volumes/Data" + cache.path(percentEncoded: false))
        #expect(sandbox.pathGuard().verdict(for: cacheThroughData).allowedPath == cache.path(percentEncoded: false))
    }

    @Test("Refuses disks that must not be touched", arguments: [
        ("/Volumes/Backup/Backups.backupdb/Mac/latest", GuardReason.timeMachine),
        ("/Volumes/.timemachine/abc/2026-12-01.backup/file", .timeMachine),
        ("/Volumes/NAS/share/file.mov", .networkVolume),
        ("/Volumes/Disc/file.txt", .readOnlyVolume),
        ("/Volumes/Ext", .volumeRoot)
    ])
    func refusesVolumes(path: String, reason: GuardReason) {
        let inspector = FakeInspector(volumes: [
            FakeInspector.volume("/Volumes/Backup", timeMachine: true),
            FakeInspector.volume("/Volumes/NAS", network: true),
            FakeInspector.volume("/Volumes/Disc", readOnly: true),
            FakeInspector.volume("/Volumes/Ext")
        ])
        #expect(sandbox.pathGuard(inspector).verdict(for: URL(filePath: path)) == .refused(reason))
    }

    @Test("Allows items on a writable external disk")
    func allowsExternalItems() {
        let inspector = FakeInspector(volumes: [FakeInspector.volume("/Volumes/Ext")])
        #expect(sandbox.pathGuard(inspector).verdict(for: URL(filePath: "/Volumes/Ext/junk.tmp")).allowedPath == "/Volumes/Ext/junk.tmp")
    }

    @Test("Refuses Apple apps and anything inside them")
    func refusesAppleApps() {
        let pages = sandbox.url("Applications/Pages.app")
        let thing = sandbox.url("Applications/Thing.app")
        let inspector = FakeInspector(bundleIdentifiers: [
            FakeInspector.trimmed(pages): "com.apple.iWork.Pages",
            FakeInspector.trimmed(thing): "com.example.thing"
        ])
        let pathGuard = sandbox.pathGuard(inspector)
        #expect(pathGuard.verdict(for: pages) == .refused(.appleApp))
        #expect(pathGuard.verdict(for: pages.appending(path: "Contents/Resources/x")) == .refused(.appleApp))
        #expect(pathGuard.verdict(for: thing).isAllowed)
    }

    @Test("Refuses anything that is not a local file URL")
    func refusesInvalidURLs() throws {
        let web = try #require(URL(string: "https://example.com/file"))
        #expect(sandbox.pathGuard().verdict(for: web) == .refused(.invalidPath))
    }

    @Test("Folds names the way APFS does", arguments: [
        ("Pictures/Photos Library.photo\u{017F}library", GuardReason.photos),
        ("Library/Containers/com.apple.Mobile\u{017F}MS", .messages),
        ("Library/Application Support/CloudDoc\u{017F}", .iCloudDrive),
        ("Library/\u{212A}eychains/login.keychain-db", .keychains),
        ("Library/Keychain\u{017F}", .keychains),
        ("Library/Caches/Cloud\u{212A}it", .appleCache)
    ])
    func foldsLikeAPFS(path: String, reason: GuardReason) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)) == .refused(reason))
    }

    @Test("Returns an existing item with the name stored on disk")
    func storedName() throws {
        try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/Cache.db"))
        let verdict = sandbox.pathGuard().verdict(for: sandbox.home("library/caches/COM.EXAMPLE.APP/cache.DB"))
        #expect(verdict.allowedPath == sandbox.home("Library/Caches/com.example.app/Cache.db").path(percentEncoded: false))
    }

    @Test("Refuses data of Apple services tied to iCloud, the keychain and Home in every cache and container folder", arguments: [
        "Library/Caches/com.apple.icloudmailagent",
        "Library/Caches/com.apple.keychainsharingmessagingd/x",
        "Library/Caches/homed",
        "Library/Containers/com.apple.CloudDocs.iCloudDriveFileProvider",
        "Library/Group Containers/group.com.apple.iCloudDrive",
        "Library/Group Containers/group.com.apple.icloud.findmydevice.shared-configuration",
        "Library/Application Support/com.apple.akd",
        "Library/HomeKit/data"
    ])
    func refusesAppleServiceData(path: String) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)) == .refused(.appleCache))
    }

    @Test("Refuses Apple service caches in the per-user cache folder")
    func refusesAppleServiceDataInUserCacheFolder() {
        for name in ["com.apple.akd", "com.apple.bird", "com.apple.cloudd", "homed"] {
            #expect(sandbox.pathGuard().verdict(for: sandbox.url(name)) == .refused(.appleCache))
        }
    }

    @Test("Allows other Apple caches", arguments: [
        "Library/Caches/com.apple.Safari",
        "Library/Application Support/com.apple.sharedfilelist"
    ])
    func allowsOtherAppleCaches(path: String) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)).isAllowed)
    }

    @Test("Refuses Messages and Mail data in shared containers", arguments: [
        ("Library/Group Containers/com.apple.messages/x", GuardReason.messages),
        ("Library/Group Containers/com.apple.MailPersonaStorage", .mail)
    ])
    func refusesSharedMessagesAndMail(path: String, reason: GuardReason) {
        #expect(sandbox.pathGuard().verdict(for: sandbox.home(path)) == .refused(reason))
    }

    @Test("Refuses a folder that contains a photo library anywhere inside it")
    func folderWithPhotoLibrary() throws {
        try sandbox.makeFolder(sandbox.home("Desktop/Old/Archive/Trip.photoslibrary/database"))
        #expect(sandbox.pathGuard().verdict(for: sandbox.home("Desktop/Old")) == .refused(.photos))
        #expect(sandbox.pathGuard().verdict(for: sandbox.home("Desktop/Old/Archive")) == .refused(.photos))
        try sandbox.makeFolder(sandbox.home("Desktop/Older/Trip.photo\u{017F}library"))
        #expect(sandbox.pathGuard().verdict(for: sandbox.home("Desktop/Older")) == .refused(.photos))
    }

    @Test("Refuses a folder that contains an Apple app or this app")
    func folderWithProtectedApps() throws {
        let pages = sandbox.home("Downloads/Tools/Pages.app")
        let copy = sandbox.home("Downloads/Builds/Copy.app")
        let thing = sandbox.home("Downloads/Other/Thing.app")
        for app in [pages, copy, thing] {
            try sandbox.makeFolder(app.appending(path: "Contents"))
        }
        let inspector = FakeInspector(bundleIdentifiers: [
            FakeInspector.trimmed(pages): "com.apple.iWork.Pages",
            FakeInspector.trimmed(copy): Sandbox.bundleIdentifier,
            FakeInspector.trimmed(thing): "com.example.thing"
        ])
        let pathGuard = sandbox.pathGuard(inspector)
        #expect(pathGuard.verdict(for: sandbox.home("Downloads/Tools")) == .refused(.appleApp))
        #expect(pathGuard.verdict(for: sandbox.home("Downloads/Builds")) == .refused(.ownApp))
        #expect(pathGuard.verdict(for: copy) == .refused(.ownApp))
        #expect(pathGuard.verdict(for: sandbox.home("Downloads/Other")).isAllowed)
    }

    @Test("Refuses a folder whose contents cannot be read in full")
    func refusesUnreadableContents() throws {
        let locked = try sandbox.makeFolder(sandbox.home("Downloads/Old/locked"))
        try sandbox.makeFolder(locked.appending(path: "Trip.photoslibrary"))
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path(percentEncoded: false))
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path(percentEncoded: false)) }
        #expect(sandbox.pathGuard().verdict(for: sandbox.home("Downloads/Old")) == .refused(.invalidPath))
    }

    @Test("A combining mark right after a slash does not hide a protected folder")
    func combiningMarkAfterSlash() throws {
        try sandbox.makeFolder(sandbox.home("Projects"))
        try sandbox.makeSymlink(sandbox.home("Projects/keys"), to: sandbox.home("Library/Keychains"))
        #expect(sandbox.pathGuard().verdict(for: sandbox.home("Library/Containers/com.apple.mail/\u{301}x")) == .refused(.mail))
        #expect(sandbox.pathGuard().verdict(for: sandbox.home("Projects/keys/\u{301}a")) == .refused(.keychains))
    }

    @Test("Does not look inside the target of a link")
    func linkToFolderWithPhotoLibrary() throws {
        try sandbox.makeFolder(sandbox.home("Desktop/Old/Trip.photoslibrary"))
        let link = try sandbox.makeSymlink(sandbox.home("Downloads/old-desktop"), to: sandbox.home("Desktop/Old"))
        #expect(sandbox.pathGuard().verdict(for: link).isAllowed)
    }

    @Test("Refuses items on disks the Finder hides, except the startup disk")
    func refusesHiddenVolumes() {
        let inspector = FakeInspector(volumes: [FakeInspector.volume("/Volumes/Recovery", browsable: false)])
        #expect(sandbox.pathGuard(inspector).verdict(for: URL(filePath: "/Volumes/Recovery/staging")) == .refused(.system))
    }

    @Test("Refuses system and personal data on another disk", arguments: [
        ("/Volumes/Ext/System/Library", GuardReason.system),
        ("/Volumes/Ext/Users", .otherUser),
        ("/Volumes/Ext/Users/bob", .otherUser),
        ("/Volumes/Ext/Users/bob/Library", .otherUser),
        ("/Volumes/Ext/Users/bob/Library/Messages/chat.db", .messages),
        ("/Volumes/Ext/Users/bob/Library/Mail", .mail),
        ("/Volumes/Ext/Users/bob/Library/Keychains", .keychains),
        ("/Volumes/Ext/Users/bob/Library/Containers", .mail),
        ("/Volumes/Ext/Users/bob/Library/Containers/com.apple.MobileSMS/Data", .messages),
        ("/Volumes/Ext/Users/bob/Library/Group Containers/group.com.apple.messages", .messages),
        ("/Volumes/Ext/Users/bob/Library/Caches/CloudKit", .appleCache)
    ])
    func refusesDataOnOtherDisks(path: String, reason: GuardReason) {
        let inspector = FakeInspector(volumes: [FakeInspector.volume("/Volumes/Ext")])
        #expect(sandbox.pathGuard(inspector).verdict(for: URL(filePath: path)) == .refused(reason))
    }

    @Test("Allows ordinary user files on another disk")
    func allowsUserFilesOnOtherDisks() {
        let inspector = FakeInspector(volumes: [FakeInspector.volume("/Volumes/Ext")])
        let path = "/Volumes/Ext/Users/bob/Downloads/old.dmg"
        #expect(sandbox.pathGuard(inspector).verdict(for: URL(filePath: path)).allowedPath == path)
    }

    @Test("Protects the destination of a linked data folder")
    func refusesLinkedDataDestination() throws {
        let real = try sandbox.makeFolder(sandbox.url("Elsewhere/Messages"))
        try sandbox.makeSymlink(sandbox.home("Library/Messages"), to: real)
        #expect(sandbox.pathGuard().verdict(for: real) == .refused(.messages))
    }

    @Test("Refuses a relative path")
    func refusesRelativePaths() {
        let relative = URL(filePath: "Library/Caches/com.example.app", relativeTo: sandbox.home)
        #expect(sandbox.pathGuard().verdict(for: relative) == .refused(.invalidPath))
    }

    @Test("The real environment protects the real home and allows the temporary folder")
    func realEnvironment() {
        let environment = GuardEnvironment.current(appBundle: URL(filePath: "/Applications/MacClean.app"), bundleIdentifier: "local.macclean")
        let pathGuard = PathGuard(environment: environment)
        let home = environment.homeDirectory
        #expect(pathGuard.verdict(for: home.appending(path: "Library/Keychains")) == .refused(.keychains))
        #expect(pathGuard.verdict(for: home.appending(path: "Documents")) == .refused(.userFolder))
        #expect(pathGuard.verdict(for: URL(filePath: "/Users/Shared/file")) == .refused(.otherUser))
        #expect(pathGuard.verdict(for: home.appending(path: "Library/Caches/com.example.app/cache.db")).isAllowed)
        #expect(pathGuard.verdict(for: sandbox.url("scratch.tmp")).isAllowed)
    }
}
