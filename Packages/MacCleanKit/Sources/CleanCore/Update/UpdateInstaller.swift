import CryptoKit
import Foundation
import SystemTools

public enum UpdateError: Error, Equatable, Sendable {
    case notInstallable
    case refused(GuardReason)
    case needsInstaller
    case appIsOpen
    case downloadFailed
    case checksumMismatch
    case unreadablePackage
    case wrongApp
    case notNewer
    case differentSignature
    case rejectedByGatekeeper
    case replaceFailed
}

public struct UpdateInstaller: Sendable {
    private let policy: RemovalPolicy
    private let downloader: any UpdateDownloading
    private let verifier: any SignatureVerifying
    private let runner: any ToolRunning
    private let remover: any FileRemoving

    public init(policy: RemovalPolicy) {
        self.init(
            policy: policy, downloader: HTTPSDownloader(), verifier: CodeSignatureVerifier(), runner: ToolRunner(),
            remover: SystemFileRemover()
        )
    }

    init(
        policy: RemovalPolicy,
        downloader: any UpdateDownloading,
        verifier: any SignatureVerifying,
        runner: any ToolRunning,
        remover: any FileRemoving
    ) {
        self.policy = policy
        self.downloader = downloader
        self.verifier = verifier
        self.runner = runner
        self.remover = remover
    }

    @concurrent
    public func install(
        _ package: UpdatePackage,
        over app: URL,
        isOpen: @Sendable () async -> Bool
    ) async throws(UpdateError) {
        guard UpdatePackage.isInstallable(package.url) else { throw .notInstallable }
        let installed = try allowed(app)
        guard !(await isOpen()) else { throw .appIsOpen }
        guard let staging = try? FileManager.default.url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: installed, create: true
        ) else { throw .replaceFailed }
        defer { try? FileManager.default.removeItem(at: staging) }

        let archive = staging.appending(path: "package.\(package.url.pathExtension.lowercased())")
        do {
            try await downloader.download(package.url, to: archive)
        } catch {
            throw .downloadFailed
        }
        try check(archive, against: package.checksum)
        let candidate = try await unpack(archive, in: staging, named: installed.lastPathComponent)
        try await validate(candidate, replacing: installed)
        guard !(await isOpen()) else { throw .appIsOpen }
        try replace(try allowed(app), with: candidate)
    }

    private func allowed(_ app: URL) throws(UpdateError) -> URL {
        switch policy.verdict(for: app) {
        case .refused(let reason):
            throw .refused(reason)
        case .allowed(let location):
            let parent = location.deletingLastPathComponent().path(percentEncoded: false)
            guard access(parent, W_OK) == 0, access(location.path(percentEncoded: false), W_OK) == 0 else {
                throw .needsInstaller
            }
            return location
        }
    }

    private func check(_ archive: URL, against checksum: UpdatePackage.Checksum?) throws(UpdateError) {
        guard let checksum else { return }
        guard let data = try? Data(contentsOf: archive, options: .alwaysMapped) else { throw .downloadFailed }
        let matches: Bool
        switch checksum {
        case .sha256(let expected):
            matches = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == expected.lowercased()
        case .sha512(let expected):
            matches = Data(SHA512.hash(data: data)).base64EncodedString() == expected
        case .edSignature(let signature, let publicKey):
            guard let signatureData = Data(base64Encoded: signature), let keyData = Data(base64Encoded: publicKey),
                  let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData)
            else { throw .checksumMismatch }
            matches = key.isValidSignature(signatureData, for: data)
        }
        guard matches else { throw .checksumMismatch }
    }

    private func unpack(_ archive: URL, in staging: URL, named name: String) async throws(UpdateError) -> URL {
        let folder = staging.appending(path: "unpacked", directoryHint: .isDirectory)
        if archive.pathExtension == "zip" {
            try await tool("/usr/bin/ditto", ["-x", "-k", archive.plainPath, folder.plainPath])
            return try application(in: folder, named: name)
        }
        let mount = staging.appending(path: "mount", directoryHint: .isDirectory)
        try await tool("/usr/bin/hdiutil", [
            "attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.plainPath, archive.plainPath
        ])
        do throws(UpdateError) {
            let source = try application(in: mount, named: name)
            let copy = folder.appending(path: source.lastPathComponent)
            try await tool("/usr/bin/ditto", [source.plainPath, copy.plainPath])
            await detach(mount)
            return copy
        } catch {
            await detach(mount)
            throw error
        }
    }

    private func detach(_ mount: URL) async {
        _ = try? await runner.run(ToolInvocation(URL(filePath: "/usr/bin/hdiutil"), ["detach", mount.plainPath, "-force"]))
    }

    private func tool(_ path: String, _ arguments: [String]) async throws(UpdateError) {
        let invocation = ToolInvocation(URL(filePath: path), arguments, timeout: .seconds(600))
        guard let output = try? await runner.run(invocation), output.succeeded else { throw .unreadablePackage }
    }

    private func application(in folder: URL, named name: String) throws(UpdateError) -> URL {
        let contents = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isSymbolicLinkKey])) ?? []
        let apps = contents.filter { url in
            url.pathExtension == "app" && (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false
        }
        guard let app = apps.first(where: { $0.lastPathComponent == name }) ?? (apps.count == 1 ? apps.first : nil) else {
            throw .unreadablePackage
        }
        return app
    }

    private func validate(_ candidate: URL, replacing installed: URL) async throws(UpdateError) {
        guard let new = Self.info(candidate), let old = Self.info(installed),
              let identifier = new["CFBundleIdentifier"] as? String, identifier == old["CFBundleIdentifier"] as? String
        else { throw .wrongApp }
        guard Self.isUpgrade(from: old, to: new) else { throw .notNewer }
        guard Self.runsOnAppleSilicon(candidate) else { throw .wrongApp }
        guard verifier.isSameSigner(candidate, as: installed) else { throw .differentSignature }
        let assessment = ToolInvocation(
            URL(filePath: "/usr/sbin/spctl"), ["--assess", "--type", "execute", candidate.plainPath], timeout: .seconds(300)
        )
        guard let output = try? await runner.run(assessment), output.succeeded else { throw .rejectedByGatekeeper }
    }

    private func replace(_ installed: URL, with candidate: URL) throws(UpdateError) {
        let trashed: URL
        do {
            trashed = try remover.trash(installed)
        } catch {
            throw .replaceFailed
        }
        do {
            try FileManager.default.moveItem(at: candidate, to: installed)
        } catch {
            try? FileManager.default.moveItem(at: trashed, to: installed)
            throw .replaceFailed
        }
    }

    private static func isUpgrade(from old: [String: Any], to new: [String: Any]) -> Bool {
        var isNewer = false
        for key in ["CFBundleShortVersionString", "CFBundleVersion"] {
            guard let newValue = new[key] as? String, let oldValue = old[key] as? String else { continue }
            guard !VersionNumber.isNewer(oldValue, than: newValue) else { return false }
            isNewer = isNewer || VersionNumber.isNewer(newValue, than: oldValue)
        }
        return isNewer
    }

    private static func runsOnAppleSilicon(_ app: URL) -> Bool {
        guard let architectures = Bundle(url: app)?.executableArchitectures, !architectures.isEmpty else { return true }
        return architectures.contains { $0.intValue == NSBundleExecutableArchitectureARM64 }
    }

    private static func info(_ app: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: app.appending(path: "Contents/Info.plist")) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }
}
