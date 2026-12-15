import Darwin
import Foundation

public struct AppInventory: Sendable {
    private static let securityVendors = [
        "com.crowdstrike.", "com.sentinelone.", "com.sophos.", "com.eset.", "com.malwarebytes.", "com.bitdefender.",
        "com.avast.", "com.avg.", "com.norton.", "com.symantec.", "com.mcafee.", "com.kaspersky.", "com.trendmicro.",
        "com.paloaltonetworks.", "com.carbonblack.", "com.cisco.amp.", "com.jamf.protect.", "com.microsoft.wdav",
        "at.obdev.littlesnitch", "com.objective-see."
    ]
    private static let endpointSecurity = "com.apple.developer.endpoint-security.client"
    private static let networkExtension = "com.apple.developer.networking.networkextension"

    public let folders: [URL]
    public let extraApps: [URL]
    private let signatures: SignatureReader

    public init(folders: [URL], extraApps: [URL] = []) {
        self.init(folders: folders, extraApps: extraApps, signatures: .system)
    }

    init(folders: [URL], extraApps: [URL], signatures: SignatureReader) {
        self.folders = folders
        self.extraApps = extraApps
        self.signatures = signatures
    }

    public static func standardFolders(home: URL) -> [URL] {
        [URL(filePath: "/Applications", directoryHint: .isDirectory), home.appending(path: "Applications", directoryHint: .isDirectory)]
    }

    public func scan() -> [InstalledApp] {
        bundleURLs().map(Self.basicApp)
    }

    public func scanWithSignatures() -> [InstalledApp] {
        bundleURLs().map(signedApp)
    }

    private func bundleURLs() -> [URL] {
        var seen = Set<String>()
        return (folders.flatMap { Self.bundles(in: $0, depth: 2) } + extraApps).filter { url in
            seen.insert(url.path(percentEncoded: false).lowercased()).inserted
        }
    }

    private static func bundles(in folder: URL, depth: Int) -> [URL] {
        FolderListing.items(in: folder).flatMap { item -> [URL] in
            guard item.isDirectory, !item.isSymbolicLink else { return [] }
            if item.fileExtension == "app" {
                return [item.url]
            }
            return depth > 1 ? bundles(in: item.url, depth: depth - 1) : []
        }
    }

    private static func basicApp(at url: URL) -> InstalledApp {
        let info = BundleInfo(bundle: url)
        return InstalledApp(url: url, bundleIdentifier: info?.bundleIdentifier, name: name(of: url, info: info), version: info?.version)
    }

    private func signedApp(at url: URL) -> InstalledApp {
        let info = BundleInfo(bundle: url)
        let identifier = info?.bundleIdentifier
        let team = signatures.team(of: url)
        return InstalledApp(
            url: url,
            bundleIdentifier: identifier,
            name: Self.name(of: url, info: info),
            version: info?.version,
            origin: Self.origin(of: url),
            teamIdentifier: team,
            privilegedHelpers: (info?.values["SMPrivilegedExecutables"] as? [String: Any]).map { Array($0.keys).sorted() } ?? [],
            isSecuritySoftware: isSecuritySoftware(url, identifier: identifier),
            vendorUninstaller: team.flatMap { vendorUninstaller(for: url, team: $0) }
        )
    }

    private static func name(of url: URL, info: BundleInfo?) -> String {
        info?.string("CFBundleDisplayName") ?? info?.string("CFBundleName") ?? url.deletingPathExtension().lastPathComponent
    }

    private static func origin(of url: URL) -> InstalledApp.Origin {
        if FolderListing.exists(url.appending(path: "Contents/_MASReceipt/receipt")) {
            return .appStore
        }
        let canMove = [url, url.deletingLastPathComponent()].allSatisfy { access($0.path(percentEncoded: false), W_OK) == 0 }
        return canMove ? .dragged : .installer
    }

    private func isSecuritySoftware(_ url: URL, identifier: String?) -> Bool {
        let key = identifier?.lowercased() ?? ""
        if Self.securityVendors.contains(where: { key.hasPrefix($0) }) {
            return true
        }
        return FolderListing.items(in: url.appending(path: "Contents/Library/SystemExtensions"))
            .filter { !$0.isSymbolicLink && $0.fileExtension == "systemextension" }
            .contains { extensionItem in
                guard let entitlements = signatures.details(extensionItem.url)?.entitlements else { return true }
                return entitlements[Self.endpointSecurity] as? Bool == true || entitlements[Self.networkExtension] != nil
            }
    }

    private func vendorUninstaller(for url: URL, team: String) -> URL? {
        let name = url.deletingPathExtension().lastPathComponent
        let parent = url.deletingLastPathComponent()
        let siblings = ["Uninstall \(name).app", "\(name) Uninstaller.app"].map { parent.appending(path: $0) }
        let inside = [url.appending(path: "Contents/Resources"), url.appending(path: "Contents/Library")]
            .flatMap(FolderListing.items)
            .filter { !$0.isSymbolicLink && $0.isDirectory && $0.fileExtension == "app" && $0.nameKey.contains("uninstall") }
            .map(\.url)
        return (siblings + inside).first { candidate in
            (try? candidate.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false
                && signatures.team(of: candidate) == team
        }
    }
}
