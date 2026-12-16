import CryptoKit
import Foundation
import SystemTools
import Testing
@testable import CleanCore

@Suite("Update installer")
struct UpdateInstallerTests {
    let sandbox: Sandbox
    let installed: URL
    let package: URL

    init() throws {
        sandbox = try Sandbox()
        installed = sandbox.home("Applications/Sample.app")
        package = sandbox.url("Server/Sample.zip")
        try Self.makeApp(at: installed, version: "1.0")
    }

    private struct LocalDownloader: UpdateDownloading {
        let source: URL

        func download(_ url: URL, to destination: URL) async throws {
            try FileManager.default.copyItem(at: source, to: destination)
        }
    }

    private struct FixedVerifier: SignatureVerifying {
        let accepts: Bool

        func isSameSigner(_ candidate: URL, as installed: URL) -> Bool {
            accepts
        }
    }

    private struct Gatekeeper: ToolRunning {
        let accepts: Bool

        func run(_ invocation: ToolInvocation) async throws(ToolError) -> ToolOutput {
            if invocation.executable.lastPathComponent == "spctl" {
                return ToolOutput(status: accepts ? 0 : 3, standardOutput: "", standardError: "")
            }
            return try await ToolRunner().run(invocation)
        }
    }

    private static func makeApp(at url: URL, version: String, identifier: String = "com.example.sample") throws {
        let contents = url.appending(path: "Contents/MacOS")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: URL(filePath: "/usr/bin/true"), to: contents.appending(path: "Sample"))
        let info: [String: Any] = [
            "CFBundleIdentifier": identifier, "CFBundleShortVersionString": version, "CFBundleExecutable": "Sample",
            "CFBundlePackageType": "APPL"
        ]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: url.appending(path: "Contents/Info.plist"))
    }

    private func pack(version: String, identifier: String = "com.example.sample", signing: Bool = false) async throws {
        let app = sandbox.url("Build/Sample.app")
        try Self.makeApp(at: app, version: version, identifier: identifier)
        if signing {
            try await sign(app)
        }
        try sandbox.makeFolder(package.deletingLastPathComponent())
        let output = try await ToolRunner().run(ToolInvocation(
            URL(filePath: "/usr/bin/ditto"),
            ["-c", "-k", "--keepParent", app.path(percentEncoded: false), package.path(percentEncoded: false)]
        ))
        try #require(output.succeeded)
    }

    private func install(
        checksum: UpdatePackage.Checksum? = nil,
        signed: Bool = true,
        gatekeeper: Bool = true,
        isOpen: Bool = false,
        url: String = "https://example.com/Sample.zip"
    ) async throws {
        let installer = UpdateInstaller(
            policy: try sandbox.policy(), downloader: LocalDownloader(source: package), verifier: FixedVerifier(accepts: signed),
            runner: Gatekeeper(accepts: gatekeeper), remover: FakeRemover(trash: sandbox.url("FakeTrash"))
        )
        try await installer.install(
            UpdatePackage(url: try #require(URL(string: url)), checksum: checksum), over: installed, isOpen: { isOpen }
        )
    }

    private func version(of app: URL) throws -> String? {
        let data = try Data(contentsOf: app.appending(path: "Contents/Info.plist"))
        return (try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])?["CFBundleShortVersionString"] as? String
    }

    private var trashed: [URL] {
        (try? FileManager.default.contentsOfDirectory(at: sandbox.url("FakeTrash"), includingPropertiesForKeys: nil)) ?? []
    }

    @Test("Updates the app and sends the old one to the Trash")
    func updates() async throws {
        try await pack(version: "2.0")
        try await install()
        #expect(try version(of: installed) == "2.0")
        #expect(try trashed.map { try version(of: $0) } == ["1.0"])
    }

    @Test("A package that fails a check is not installed", arguments: [
        (UpdateError.differentSignature, "2.0", "com.example.sample", false, true),
        (.rejectedByGatekeeper, "2.0", "com.example.sample", true, false),
        (.wrongApp, "2.0", "com.example.other", true, true),
        (.notNewer, "1.0", "com.example.sample", true, true)
    ])
    func refused(expected: UpdateError, version new: String, identifier: String, signed: Bool, gatekeeper: Bool) async throws {
        try await pack(version: new, identifier: identifier)
        await #expect(throws: expected) { try await install(signed: signed, gatekeeper: gatekeeper) }
        #expect(try version(of: installed) == "1.0")
        #expect(trashed.isEmpty)
    }

    @Test("An app without a developer team is not updated by the real verifier")
    func realVerifier() async throws {
        try await sign(installed)
        try await pack(version: "2.0", signing: true)
        let installer = UpdateInstaller(
            policy: try sandbox.policy(), downloader: LocalDownloader(source: package), verifier: CodeSignatureVerifier(),
            runner: Gatekeeper(accepts: true), remover: FakeRemover(trash: sandbox.url("FakeTrash"))
        )
        let update = UpdatePackage(url: try #require(URL(string: "https://example.com/Sample.zip")))
        await #expect(throws: UpdateError.differentSignature) {
            try await installer.install(update, over: installed, isOpen: { false })
        }
        #expect(try version(of: installed) == "1.0")
    }

    private func sign(_ app: URL) async throws {
        let output = try await ToolRunner().run(ToolInvocation(
            URL(filePath: "/usr/bin/codesign"), ["--force", "--sign", "-", app.path(percentEncoded: false)]
        ))
        try #require(output.succeeded)
    }

    @Test("A wrong checksum or signature stops the install", arguments: [
        UpdatePackage.Checksum.sha256("00"), .sha512("AAAA"), .edSignature(signature: "AAAA", publicKey: "AAAA")
    ])
    func checksum(value: UpdatePackage.Checksum) async throws {
        try await pack(version: "2.0")
        await #expect(throws: UpdateError.checksumMismatch) { try await install(checksum: value) }
        #expect(try version(of: installed) == "1.0")
    }

    @Test("A valid EdDSA signature is accepted")
    func edSignature() async throws {
        try await pack(version: "2.0")
        let key = Curve25519.Signing.PrivateKey()
        let signature = try key.signature(for: Data(contentsOf: package)).base64EncodedString()
        try await install(checksum: .edSignature(signature: signature, publicKey: key.publicKey.rawRepresentation.base64EncodedString()))
        #expect(try version(of: installed) == "2.0")
    }

    @Test("An open app is not replaced, and only HTTPS is accepted")
    func openAndPlainHTTP() async throws {
        try await pack(version: "2.0")
        await #expect(throws: UpdateError.appIsOpen) { try await install(isOpen: true) }
        await #expect(throws: UpdateError.notInstallable) { try await install(url: "http://example.com/Sample.zip") }
        #expect(try version(of: installed) == "1.0")
    }

    private static let signedApps = ["Obsidian", "Bitwarden", "Discord", "Brave Browser"]
        .map { URL(filePath: "/Applications/\($0).app") }
        .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }

    @Test("The real verifier tells two developers apart", .enabled(if: signedApps.count >= 2))
    func developers() throws {
        let verifier = CodeSignatureVerifier()
        let first = try #require(Self.signedApps.first)
        let second = try #require(Self.signedApps.dropFirst().first)
        #expect(verifier.isSameSigner(first, as: first))
        #expect(!verifier.isSameSigner(second, as: first))
    }

    @Test("The real verifier accepts Apple code against itself only")
    func apple() {
        let verifier = CodeSignatureVerifier()
        let calculator = URL(filePath: "/System/Applications/Calculator.app")
        #expect(verifier.isSameSigner(calculator, as: calculator))
        #expect(!verifier.isSameSigner(URL(filePath: "/System/Applications/Chess.app"), as: calculator))
    }
}
