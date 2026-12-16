import Foundation
import Synchronization
import Testing
@testable import FileWalker

@Suite("Space map")
struct SpaceMapTests {
    let tree: FixtureTree

    init() throws {
        tree = try FixtureTree.sample()
    }

    @Test("Children come largest first and carry their nested folders")
    func ordered() async throws {
        let map = try await FileWalker().spaceTree(of: tree.root).map(at: [])
        #expect(map.focus.children.first?.name == "cache")
        #expect(map.focus.children.map(\.size) == map.focus.children.map(\.size).sorted(by: >))
        #expect(map.totalBytes == tree.expectedTotals().bytes)
        let docs = try #require(map.focus.children.first { $0.name == "docs" })
        #expect(docs.children.map(\.name) == ["report.pdf", "old"])
    }

    @Test("Items over the limit are summed as omitted")
    func omitted() async throws {
        let space = try await FileWalker().spaceTree(of: tree.root)
        let map = space.map(at: [], limits: SpaceMap.Limits(listed: 1))
        #expect(map.focus.children.count == 1)
        #expect(map.focus.omittedSize + map.focus.children[0].size + tree.allocatedSize("") == map.focus.size)
    }

    @Test("Partial maps follow the focus and end with the sizes of the finished tree")
    func partial() async throws {
        let maps = Mutex<[SpaceMap]>([])
        let space = try await FileWalker(options: WalkOptions(maxConcurrency: 1))
            .spaceTree(of: tree.root, focus: { ["docs"] }, partial: { map in maps.withLock { $0.append(map) } })
        let received = maps.withLock { $0 }
        let first = try #require(received.first)
        #expect(first.totalBytes <= space.size(of: space.rootID))
        #expect(first.totalBytes > tree.allocatedSize(""))
        #expect(first.trail == ["docs"])
        #expect(first.focus.name == "docs")
    }

    @Test("A trail that no longer exists stops at the last folder found")
    func missingTrail() async throws {
        let map = try await FileWalker().spaceTree(of: tree.root).map(at: ["docs", "gone", "deeper"])
        #expect(map.trail == ["docs"])
    }

    @Test("Removing an item takes its size from every folder above it")
    func removal() async throws {
        let space = try await FileWalker().spaceTree(of: tree.root)
        let before = space.map(at: [])
        let docs = try #require(before.focus.children.first { $0.name == "docs" })
        let report = try #require(docs.children.first { $0.name == "report.pdf" })
        space.remove(at: ["docs", "report.pdf"])
        let after = space.map(at: [])
        #expect(after.totalBytes == before.totalBytes - report.size)
        #expect(after.focus.children.first { $0.name == "docs" }?.size == docs.size - report.size)
        #expect(space.path(following: ["docs", "report.pdf"]) == nil)
    }
}
