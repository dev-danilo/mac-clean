import Foundation
import Testing
@testable import Scanners

@Suite("Disks")
struct DiskJunkTests {
    let sandbox: ScanSandbox

    init() throws {
        sandbox = try ScanSandbox()
    }

    @Test("Finds AppleDouble files, .DS_Store and the items in this user's Trash of the disk")
    func findsJunk() async throws {
        let disk = sandbox.home("Disk")
        try sandbox.file(disk.appending(path: ".DS_Store"), size: 10)
        try sandbox.file(disk.appending(path: "Photos/._trip.jpg"), size: 10)
        try sandbox.file(disk.appending(path: "Photos/trip.jpg"), size: 10)
        try sandbox.file(disk.appending(path: ".Trashes/501/old/a.bin"), size: 100_000)
        try sandbox.file(disk.appending(path: ".Trashes/502/other.bin"), size: 10)
        try sandbox.file(disk.appending(path: ".Spotlight-V100/.DS_Store"), size: 10)

        let junk = try await DiskJunkScanner(root: disk, userID: 501).scan()

        #expect(Set(junk.items.filter { $0.kind == .metadata }.map(\.url.lastPathComponent)) == [".DS_Store", "._trip.jpg"])
        #expect(junk.items.filter { $0.kind == .trash }.map(\.url.lastPathComponent) == ["old"])
        #expect(junk.bytes(of: .trash) >= 100_000)
        #expect(sandbox.exists(disk.appending(path: "Photos/._trip.jpg")))
    }

    @Test("A linked Trash of the disk is not followed, and the rest is still found")
    func linkedTrash() async throws {
        let disk = sandbox.home("Disk")
        try sandbox.file("Elsewhere/501/keep.bin")
        try sandbox.file(disk.appending(path: "._a"), size: 10)
        try sandbox.symlink("Disk/.Trashes", to: sandbox.home("Elsewhere"))

        let junk = try await DiskJunkScanner(root: disk, userID: 501).scan()

        #expect(junk.items.map(\.url.lastPathComponent) == ["._a"])
    }

    @Test("Hidden items stay out")
    func respectsVisibility() async throws {
        let disk = sandbox.home("Disk")
        try sandbox.file(disk.appending(path: "._secret"), size: 10)

        let junk = try await DiskJunkScanner(root: disk, userID: 501, isVisible: { _ in false }).scan()

        #expect(junk.items.isEmpty)
    }

    @Test("Only writable local disks other than the startup one can be cleaned or ejected")
    func access() {
        let url = URL(filePath: "/Volumes/X")
        #expect(DiskVolume(url: url, name: "X").access == .cleanable)
        #expect(DiskVolume(url: url, name: "X").canEject)
        #expect(DiskVolume(url: url, name: "X", isStartup: true).access == .startup)
        #expect(DiskVolume(url: url, name: "X", isTimeMachine: true).access == .timeMachine)
        #expect(DiskVolume(url: url, name: "X", isLocal: false).access == .network)
        #expect(DiskVolume(url: url, name: "X", isReadOnly: true).access == .readOnly)
        #expect(DiskVolume(url: url, name: "X", isReadOnly: true).canEject == false)
        #expect(DiskVolume(url: url, name: "X", isInternal: true).canEject == false)
    }
}
