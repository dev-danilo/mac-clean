import Foundation
import Testing
@testable import FileWalker

@Suite("Space tree")
struct SpaceTreeTests {
    let tree: FixtureTree

    init() throws {
        tree = try FixtureTree.sample()
    }

    private func node(_ space: SpaceTree, _ path: String) throws -> SpaceTree.NodeID {
        try path.split(separator: "/").reduce(space.rootID) { id, name in
            try #require(space.child(of: id, named: String(name)))
        }
    }

    private func expectFolderSums(_ space: SpaceTree, _ id: SpaceTree.NodeID, at relativePath: String) {
        let children = space.children(of: id)
        guard space.kind(of: id) == .directory, children.isEmpty == false else { return }
        let childTotal = children.reduce(UInt64(0)) { $0 + space.size(of: $1) }
        #expect(space.size(of: id) == tree.allocatedSize(relativePath) + childTotal, "\(relativePath)")
        for child in children {
            let name = space.name(of: child)
            expectFolderSums(space, child, at: relativePath.isEmpty ? name : relativePath + "/" + name)
        }
    }

    @Test("Every folder weighs its own size plus the sum of its children")
    func foldersSumTheirChildren() async throws {
        let space = try await FileWalker().spaceTree(of: tree.root)
        expectFolderSums(space, space.rootID, at: "")
        #expect(space.size(of: space.rootID) == tree.expectedTotals().bytes)
        #expect(space.nodeCount == tree.expectedTotals().items + 1)
    }

    @Test("Children of a folder sit together and can be found by name")
    func childrenAreContiguous() async throws {
        let space = try await FileWalker().spaceTree(of: tree.root)
        let docs = try node(space, "docs")
        #expect(Set(space.children(of: docs).map(space.name(of:))) == ["report.pdf", "old"])
        let report = try node(space, "docs/report.pdf")
        #expect(space.size(of: report) == tree.allocatedSize("docs/report.pdf"))
        let link = try node(space, "link-to-docs")
        #expect(space.kind(of: link) == .symbolicLink)
        #expect(space.children(of: link).isEmpty)
    }

    @Test("Builds the URL of a node from its path")
    func urls() async throws {
        let space = try await FileWalker().spaceTree(of: tree.root)
        let docs = try node(space, "docs")
        let old = try #require(space.child(of: docs, named: "old"))
        #expect(space.url(of: [docs, old]).path(percentEncoded: false) == tree.url("docs/old").path(percentEncoded: false))
    }

    @Test("A package becomes one item with the size of everything inside")
    func packagesAsItems() async throws {
        let space = try await FileWalker(options: WalkOptions(packageExtensions: ["app"])).spaceTree(of: tree.root)
        let app = try node(space, "Tool.app")
        #expect(space.isPackage(app))
        #expect(space.children(of: app).isEmpty)
        #expect(space.size(of: app) == tree.expectedTotals(under: "Tool.app").bytes)
        #expect(space.size(of: space.rootID) == tree.expectedTotals().bytes)
    }

    @Test("Without the option a package is an ordinary folder")
    func packagesAsFolders() async throws {
        let space = try await FileWalker().spaceTree(of: tree.root)
        let app = try node(space, "Tool.app")
        #expect(space.isPackage(app) == false)
        #expect(space.children(of: app).count == 1)
    }

    @Test("Marks a folder it cannot read")
    func inaccessible() async throws {
        let locked = try tree.directory("locked")
        try tree.file("locked/secret.txt", size: 100)
        chmod(locked.path(percentEncoded: false), 0)
        let space = try await FileWalker().spaceTree(of: tree.root)
        #expect(space.isInaccessible(try node(space, "locked")))
    }

    @Test("Node storage keeps every element across chunk boundaries")
    func nodeChunks() {
        let store = MappedStore<UInt64>(chunkShift: 2)
        for value in 0..<11 {
            #expect(store.append(UInt64(value) * 3) == value)
        }
        store[9] += 1
        #expect((0..<11).map { store[$0] } == [0, 3, 6, 9, 12, 15, 18, 21, 24, 28, 30])
    }

    @Test("Name storage keeps every name across chunk boundaries")
    func nameChunks() {
        let names = MappedNames(chunkShift: 4)
        let words = ["alpha", "beta", "gamma", "delta", "épsilon", "zeta", "an-eleven-b"]
        let locations = words.map { names.append(ArraySlice($0.utf8)) }
        let read = zip(words, locations).map { word, location in
            names.withBytes(at: location, length: word.utf8.count) { String(decoding: $0, as: UTF8.self) }
        }
        #expect(read == words)
        #expect(Set(locations.map { $0 >> 4 }).count > 1)
    }
}
