import Foundation
import SystemTools
import Testing
@testable import Scanners

@Suite("App inventory")
struct AppInventoryTests {
    let sandbox: ScanSandbox

    init() throws {
        sandbox = try ScanSandbox()
    }

    @Test("Finds apps one folder deep, with bundle ID, version, origin, helpers and Apple apps flagged")
    func inventory() throws {
        try sandbox.app("Applications/Editor.app", identifier: "com.example.editor", name: "Editor", version: "2.1")
        try sandbox.app("Applications/Vendor Suite/Suite.app", identifier: "com.vendor.suite", name: "Suite")
        let store = try sandbox.app("Applications/Store.app", identifier: "com.store.app")
        try sandbox.file(store.appending(path: "Contents/_MASReceipt/receipt"))
        let installed = try sandbox.app("Applications/Installed.app", identifier: "com.installer.app")
        try sandbox.app("Applications/Pages.app", identifier: "com.apple.iWork.Pages")
        try sandbox.app("Applications/Deep/Deeper/Hidden.app", identifier: "com.deep.hidden")
        let helper = try sandbox.app("Users/me/Applications/Helper.app", identifier: "com.helper.app")
        let info: [String: Any] = ["CFBundleIdentifier": "com.helper.app", "SMPrivilegedExecutables": ["com.helper.app.tool": "anchor apple"]]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: helper.appending(path: "Contents/Info.plist"))
        chmod(installed.path(percentEncoded: false), 0o555)

        let apps = AppInventory(folders: [sandbox.url("Applications"), sandbox.home("Applications")], extraApps: [], signatures: .unsigned)
            .scanWithSignatures()
        let byIdentifier = Dictionary(uniqueKeysWithValues: apps.compactMap { app in app.bundleIdentifier.map { ($0, app) } })

        #expect(Set(byIdentifier.keys) == ["com.example.editor", "com.vendor.suite", "com.store.app", "com.installer.app", "com.apple.iWork.Pages", "com.helper.app"])
        #expect(byIdentifier["com.example.editor"]?.version == "2.1")
        #expect(byIdentifier["com.example.editor"]?.name == "Editor")
        #expect(byIdentifier["com.example.editor"]?.origin == .dragged)
        #expect(byIdentifier["com.store.app"]?.origin == .appStore)
        #expect(byIdentifier["com.installer.app"]?.origin == .installer)
        #expect(byIdentifier["com.apple.iWork.Pages"]?.isApple == true)
        #expect(byIdentifier["com.helper.app"]?.privilegedHelpers == ["com.helper.app.tool"])
    }

    @Test("Security apps are flagged by vendor, by an endpoint security or network extension, with the vendor's uninstaller when it is signed by the same team")
    func securityApps() throws {
        let guardApp = try sandbox.app("Applications/Guard.app", identifier: "com.example.guard")
        let extensionURL = guardApp.appending(path: "Contents/Library/SystemExtensions/com.example.guard.extension.systemextension")
        try sandbox.file(extensionURL.appending(path: "Contents/Info.plist"))
        let uninstaller = try sandbox.app("Applications/Guard.app/Contents/Resources/Uninstall Guard.app", identifier: "com.example.guard.uninstaller")
        let vpn = try sandbox.app("Applications/VPN.app", identifier: "com.example.vpn")
        let vpnExtension = vpn.appending(path: "Contents/Library/SystemExtensions/com.example.vpn.tunnel.systemextension")
        try sandbox.file(vpnExtension.appending(path: "Contents/Info.plist"))
        try sandbox.app("Applications/Sentinel.app", identifier: "com.sentinelone.agent")
        let forged = try sandbox.app("Applications/Forged.app", identifier: "com.example.forged")
        try sandbox.app("Applications/Forged.app/Contents/Resources/Uninstall Forged.app", identifier: "com.evil.uninstaller")
        let signatures = SignatureReader { url in
            switch url.lastPathComponent {
            case guardApp.lastPathComponent, uninstaller.lastPathComponent, vpn.lastPathComponent, forged.lastPathComponent:
                CodeSignature.Details(team: "TEAM000001", entitlements: [:])
            case extensionURL.lastPathComponent:
                CodeSignature.Details(team: "TEAM000001", entitlements: ["com.apple.developer.endpoint-security.client": true])
            case vpnExtension.lastPathComponent:
                CodeSignature.Details(team: "TEAM000001", entitlements: ["com.apple.developer.networking.networkextension": ["packet-tunnel-provider"]])
            case "Uninstall Forged.app":
                CodeSignature.Details(team: "EVILTEAM01", entitlements: [:])
            default:
                nil
            }
        }

        let apps = AppInventory(folders: [sandbox.url("Applications")], extraApps: [], signatures: signatures).scanWithSignatures()
        let byIdentifier = Dictionary(uniqueKeysWithValues: apps.compactMap { app in app.bundleIdentifier.map { ($0, app) } })

        #expect(byIdentifier["com.example.guard"]?.isSecuritySoftware == true)
        #expect(byIdentifier["com.example.guard"]?.vendorUninstaller?.lastPathComponent == "Uninstall Guard.app")
        #expect(byIdentifier["com.example.vpn"]?.isSecuritySoftware == true)
        #expect(byIdentifier["com.sentinelone.agent"]?.isSecuritySoftware == true)
        #expect(byIdentifier["com.example.forged"]?.vendorUninstaller == nil)
    }

    @Test("An identifier that is only com.apple still counts as Apple's")
    func appleIdentifiers() {
        for identifier in ["com.apple", "COM.APPLE.Safari", "group.com.apple.notes"] {
            #expect(AppleIdentifier.matches(identifier))
        }
        #expect(!AppleIdentifier.matches("com.applesauce.app"))
    }
}

extension SignatureReader {
    static let unsigned = SignatureReader { _ in nil }
}
