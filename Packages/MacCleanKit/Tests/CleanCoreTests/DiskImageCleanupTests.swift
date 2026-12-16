import Foundation
import SystemTools
import Testing
@testable import CleanCore

@Suite("Disk image", .enabled(if: ProcessInfo.processInfo.environment["MACCLEAN_TEST_VOLUME"] != nil))
struct DiskImageCleanupTests {
    @Test("Deletes the junk of a real disk image, names what holds it and ejects it")
    func cleanAndEject() async throws {
        let root = URL(filePath: try #require(ProcessInfo.processInfo.environment["MACCLEAN_TEST_VOLUME"]), directoryHint: .isDirectory)
        let sandbox = try Sandbox()
        let policy = try sandbox.policy()
        let real = RemovalPolicy(
            pathGuard: PathGuard(environment: sandbox.environment),
            protectedItems: policy.protectedItems
        )
        let trashed = root.appending(path: ".Trashes/\(getuid())/old.bin")
        let metadata = root.appending(path: "Folder/._file")
        let kept = root.appending(path: "Folder/file")
        for url in [trashed, kept, metadata] {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data([1]).write(to: url)
        }
        let service = PermanentDeleteService(policy: real, userTrash: sandbox.userTrash)
        let urls = [trashed, metadata]

        let report = try await service.delete(
            urls.map { RemovalRequest(url: $0, allocatedSize: 1) },
            kind: .externalVolumeJunk(volume: try #require(VolumeIdentity.of(root))),
            confirmation: DeletionConfirmation(items: urls, gesture: .held(DeletionConfirmation.requiredHold))
        )

        #expect(report.entries.map(\.outcome) == [.removed, .removed])
        #expect(sandbox.exists(kept))

        let holder = Process()
        holder.executableURL = URL(filePath: "/usr/bin/tail")
        holder.arguments = ["-f", kept.path(percentEncoded: false)]
        holder.standardOutput = FileHandle.nullDevice
        try holder.run()
        try await Task.sleep(for: .seconds(1))
        let blocked = await VolumeEjector().eject(root)
        holder.terminate()
        holder.waitUntilExit()

        guard case .busy(let blockers) = blocked else {
            Issue.record("Expected a busy disk, got \(blocked)")
            return
        }
        #expect(blockers.map(\.name).contains("tail"))
        #expect(await VolumeEjector().eject(root) == .ejected)
    }
}
