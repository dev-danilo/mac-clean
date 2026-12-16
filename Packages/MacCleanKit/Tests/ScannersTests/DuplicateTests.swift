import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Scanners

@Suite("Duplicates")
struct DuplicateTests {
    let sandbox: ScanSandbox

    init() throws {
        sandbox = try ScanSandbox()
    }

    private func write(_ path: String, _ data: Data) throws -> URL {
        let url = sandbox.home(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    private func content(_ size: Int = 1_100_000, tail: UInt8 = 0) -> Data {
        var data = Data(repeating: 7, count: size)
        data[size - 1] = tail
        return data
    }

    private func scan(_ roots: [String] = [""], dependencies: Bool = false) async throws -> [DuplicateGroup] {
        try await DuplicateScanner(roots: roots.map { sandbox.home($0) }, includesDependencies: dependencies).scan()
    }

    private func names(_ groups: [DuplicateGroup]) -> [[String]] {
        groups.map { $0.files.map(\.url.lastPathComponent).sorted() }
    }

    @Test("Same content is a group whatever the name, and the oldest stays")
    func identical() async throws {
        let old = try write("Documents/original.bin", content())
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_000_000)], ofItemAtPath: old.path)
        _ = try write("Downloads/other name.dat", content())

        let groups = try await scan()

        #expect(names(groups) == [["original.bin", "other name.dat"]])
        #expect(groups[0].kept.url.lastPathComponent == "original.bin")
    }

    @Test("Files with the same beginning and a different end are not duplicates")
    func differentTail() async throws {
        _ = try write("a.bin", content(tail: 1))
        _ = try write("b.bin", content(tail: 2))

        let found = try await scan()
        #expect(found.isEmpty)
    }

    @Test("Small, hidden, packaged and dependency files stay out, and dependencies can be included")
    func exclusions() async throws {
        for path in ["small/a.bin", "small/b.bin"] {
            _ = try write(path, content(500_000))
        }
        for path in [".hidden/a.bin", "Tool.app/Contents/a.bin", "Note.rtfd/a.bin", "project/node_modules/a.bin", "plain.bin"] {
            _ = try write(path, content())
        }

        let found = try await scan()
        #expect(found.isEmpty)
        let included = try await scan(dependencies: true)
        #expect(names(included) == [["a.bin", "plain.bin"]])
    }

    @Test("Files inside a document package of the system stay out")
    func systemPackages() async throws {
        _ = try write("App.dSYM/Contents/a.bin", content())
        _ = try write("plain.bin", content())

        let found = try await scan()

        #expect(found.isEmpty)
    }

    @Test("A copy in the Trash never counts, even when the Trash is added as a folder")
    func trash() async throws {
        _ = try write(".Trash/a.bin", content())
        _ = try write("Downloads/a.bin", content())

        let found = try await scan(["Downloads", ".Trash"])

        #expect(found.isEmpty)
    }

    @Test("Hard links and overlapping folders count a file once")
    func countedOnce() async throws {
        let file = try write("Documents/sub/a.bin", content())
        try FileManager.default.linkItem(at: file, to: sandbox.home("Documents/link.bin"))

        let overlapping = try await scan(["Documents", "Documents/sub", "Documents"])
        #expect(overlapping.isEmpty)
    }

    @Test("APFS clones are flagged, separate copies are not")
    func clones() async throws {
        let first = try write("first.bin", content())
        try FileManager.default.copyItem(at: first, to: sandbox.home("clone.bin"))
        _ = try write("copy.bin", content())

        let group = try #require(try await scan().first)

        #expect(Set(group.clones.map(\.lastPathComponent)) == ["first.bin", "clone.bin"])
    }

    @Test("A file changed after the scan no longer counts as the same")
    func changed() async throws {
        _ = try write("a.bin", content())
        let second = try write("b.bin", content())
        let group = try #require(try await scan().first)
        #expect(group.files.map(\.isUnchanged) == [true, true])

        try content(tail: 9).write(to: second)

        #expect(group.files.map(\.isUnchanged).sorted { !$0 && $1 } == [false, true])
    }

    @Test("Versions of a photo are grouped, keeping the biggest, and a different one stays out")
    func similarPhotos() async throws {
        try picture("big.jpg", side: 1200, pattern: 0)
        try picture("small.jpg", side: 600, pattern: 0)
        try picture("other.jpg", side: 1200, pattern: 1)

        let groups = try await SimilarPhotoScanner(roots: [sandbox.home("")], minimumBytes: 0).scan()

        #expect(groups.map { $0.photos.map(\.file.url.lastPathComponent) } == [["big.jpg", "small.jpg"]])
    }

    private func picture(_ name: String, side: Int, pattern: Int) throws {
        let context = try #require(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let unit = CGFloat(side) / 10
        context.setFillColor(CGColor(red: pattern == 0 ? 0.9 : 0.05, green: pattern == 0 ? 0.8 : 0.1, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        context.setFillColor(CGColor(red: 0.1, green: 0.3, blue: pattern == 0 ? 0.8 : 0.9, alpha: 1))
        if pattern == 0 {
            context.fillEllipse(in: CGRect(x: unit * 2, y: unit * 2, width: unit * 6, height: unit * 6))
        } else {
            for index in stride(from: 0, to: 10, by: 2) {
                context.fill(CGRect(x: CGFloat(index) * unit, y: 0, width: unit, height: CGFloat(side)))
            }
        }
        let url = sandbox.home(name)
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        #expect(CGImageDestinationFinalize(destination))
    }
}
