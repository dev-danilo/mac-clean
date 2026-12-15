import Foundation
import Testing
import CleanCore

@Suite("Selection tree")
struct SelectionTreeTests {
    private typealias Tree = SelectionTree<String>
    private typealias Entry = SelectionEntry<String>

    private static func file(_ path: String, size: UInt64, checked: Bool = false, locked: Bool = false) -> Entry {
        Entry(key: path, payload: path, url: URL(filePath: path), size: size, isChecked: checked, isLocked: locked)
    }

    private static func folder(_ path: String, checked: Bool = false, children: [Entry]) -> Entry {
        Entry(key: path, payload: path, url: URL(filePath: path), isChecked: checked, children: children)
    }

    private static func group(_ name: String, children: [Entry]) -> Entry {
        Entry(key: name, payload: name, children: children)
    }

    private static func sample() -> Tree {
        Tree([
            group("Caches", children: [
                folder("/c/editor", children: [
                    file("/c/editor/a", size: 10),
                    file("/c/editor/b", size: 20)
                ]),
                file("/c/browser", size: 30)
            ]),
            group("Downloads", children: [
                file("/d/keep", size: 40, locked: true),
                file("/d/old.zip", size: 50)
            ])
        ])
    }

    private func id(_ tree: Tree, _ key: String) throws -> Tree.NodeID {
        try #require(tree.id(forKey: key))
    }

    @Test("Folders add up their children")
    func sizes() throws {
        let tree = Self.sample()
        #expect(tree.size(of: try id(tree, "/c/editor")) == 30)
        #expect(tree.size(of: try id(tree, "Caches")) == 60)
        #expect(tree.size(of: try id(tree, "Downloads")) == 90)
        #expect(tree.totalSize == 150)
    }

    @Test("Checking a folder checks everything below it")
    func checksSubtree() throws {
        var tree = Self.sample()
        tree.setChecked(true, for: try id(tree, "Caches"))
        for key in ["Caches", "/c/editor", "/c/editor/a", "/c/editor/b", "/c/browser"] {
            #expect(tree.state(of: try id(tree, key)) == .checked)
        }
        #expect(tree.state(of: try id(tree, "Downloads")) == .unchecked)
    }

    @Test("A folder shows the mixed state when only part of it is checked")
    func mixedState() throws {
        var tree = Self.sample()
        tree.setChecked(true, for: try id(tree, "/c/editor/a"))
        #expect(tree.state(of: try id(tree, "/c/editor")) == .mixed)
        #expect(tree.state(of: try id(tree, "Caches")) == .mixed)
        tree.setChecked(true, for: try id(tree, "/c/editor/b"))
        #expect(tree.state(of: try id(tree, "/c/editor")) == .checked)
        #expect(tree.state(of: try id(tree, "Caches")) == .mixed)
        tree.setChecked(true, for: try id(tree, "/c/browser"))
        #expect(tree.state(of: try id(tree, "Caches")) == .checked)
        tree.setChecked(false, for: try id(tree, "/c/editor/a"))
        #expect(tree.state(of: try id(tree, "/c/editor")) == .mixed)
        #expect(tree.state(of: try id(tree, "Caches")) == .mixed)
        tree.setChecked(false, for: try id(tree, "/c/editor/b"))
        tree.setChecked(false, for: try id(tree, "/c/browser"))
        #expect(tree.state(of: try id(tree, "Caches")) == .unchecked)
    }

    @Test("Toggling a mixed folder checks all of it")
    func toggleMixed() throws {
        var tree = Self.sample()
        tree.setChecked(true, for: try id(tree, "/c/editor/a"))
        tree.toggle(try id(tree, "Caches"))
        #expect(tree.state(of: try id(tree, "Caches")) == .checked)
        tree.toggle(try id(tree, "Caches"))
        #expect(tree.state(of: try id(tree, "/c/editor/a")) == .unchecked)
    }

    @Test("Default marks set on a folder reach its children")
    func defaultMarks() throws {
        let tree = Tree([Self.folder("/x", checked: true, children: [Self.file("/x/1", size: 1), Self.file("/x/2", size: 2)])])
        #expect(tree.state(of: try id(tree, "/x/2")) == .checked)
        #expect(tree.selection == SelectionSummary(bytes: 3, count: 1))
    }

    @Test("A locked item is never checked")
    func lockedItem() throws {
        var tree = Self.sample()
        let keep = try id(tree, "/d/keep")
        tree.setChecked(true, for: keep)
        #expect(tree.state(of: keep) == .unchecked)
        #expect(tree.isLocked(keep))
        tree.setChecked(true, for: try id(tree, "Downloads"))
        #expect(tree.state(of: keep) == .unchecked)
        #expect(tree.state(of: try id(tree, "Downloads")) == .checked)
        #expect(tree.removalRequests.map(\.url.path) == ["/d/old.zip"])
    }

    @Test("A folder holding a locked item is never removed whole")
    func folderWithLockedItem() throws {
        var tree = Tree([
            Self.folder("/dup", children: [
                Self.file("/dup/original", size: 5, locked: true),
                Self.file("/dup/copy", size: 5)
            ])
        ])
        tree.setChecked(true, for: try id(tree, "/dup"))
        #expect(tree.state(of: try id(tree, "/dup")) == .checked)
        #expect(tree.removalRequests.map(\.url.path) == ["/dup/copy"])
    }

    @Test("A folder whose children are all locked is locked")
    func allLocked() throws {
        let tree = Tree([Self.folder("/l", children: [Self.file("/l/1", size: 1, locked: true)])])
        #expect(tree.isLocked(try id(tree, "/l")))
    }

    @Test("The selection counts a checked folder once, with everything inside it")
    func selectionTotals() throws {
        var tree = Self.sample()
        tree.setAll(true)
        #expect(tree.removalRequests.map(\.url.path) == ["/c/editor", "/c/browser", "/d/old.zip"])
        #expect(tree.selection == SelectionSummary(bytes: 110, count: 3))
        tree.setChecked(false, for: try id(tree, "/c/editor/a"))
        #expect(tree.removalRequests.map(\.url.path) == ["/c/editor/b", "/c/browser", "/d/old.zip"])
        #expect(tree.selection == SelectionSummary(bytes: 100, count: 3))
        tree.setAll(false)
        #expect(tree.selection == .empty)
    }

    @Test("Groups without a location are never removal targets")
    func groupsAreNotTargets() throws {
        var tree = Self.sample()
        tree.setChecked(true, for: try id(tree, "Caches"))
        #expect(tree.removalRequests.allSatisfy { $0.url.path.hasPrefix("/c/") })
    }

    @Test("Removing items keeps the marks of the rest")
    func removingKeepsMarks() throws {
        var tree = Self.sample()
        tree.setChecked(true, for: try id(tree, "/c/editor/a"))
        tree.setChecked(true, for: try id(tree, "/d/old.zip"))
        let pruned = tree.removing([try id(tree, "/c/browser")])
        #expect(pruned.id(forKey: "/c/browser") == nil)
        #expect(pruned.state(of: try id(pruned, "/c/editor/a")) == .checked)
        #expect(pruned.state(of: try id(pruned, "/c/editor")) == .mixed)
        #expect(pruned.state(of: try id(pruned, "/d/old.zip")) == .checked)
        #expect(pruned.isLocked(try id(pruned, "/d/keep")))
        #expect(pruned.size(of: try id(pruned, "Caches")) == 30)
    }

    @Test("Removing every child drops the folder that held them")
    func removingEmptiesFolder() throws {
        let tree = Self.sample().removingItems(at: [URL(filePath: "/c/editor/a"), URL(filePath: "/c/editor/b")])
        #expect(tree.id(forKey: "/c/editor") == nil)
        #expect(tree.id(forKey: "Caches") != nil)
    }

    @Test("Removing cleaned items matches them by location")
    func removingItemsByLocation() throws {
        var tree = Self.sample()
        tree.setAll(true)
        let cleaned = tree.removalRequests.map(\.url)
        let rest = tree.removingItems(at: cleaned)
        #expect(rest.removalRequests.isEmpty)
        #expect(rest.id(forKey: "/d/keep") != nil)
        #expect(rest.totalSize == 40)
    }

    @Test("A new group joins the tree without losing the marks the user already changed")
    func entriesKeepMarks() {
        let first = SelectionEntry(key: "a", payload: "a", children: [
            SelectionEntry(key: "/a/1", payload: "1", url: URL(filePath: "/a/1"), size: 10, isChecked: true),
            SelectionEntry(key: "/a/2", payload: "2", url: URL(filePath: "/a/2"), size: 20, isChecked: true),
            SelectionEntry(key: "/a/3", payload: "3", url: URL(filePath: "/a/3"), size: 40, isLocked: true)
        ])
        var tree = SelectionTree([first])
        tree.setChecked(false, for: tree.id(forKey: "/a/1")!)
        let second = SelectionEntry(key: "b", payload: "b", children: [
            SelectionEntry(key: "/b/1", payload: "4", url: URL(filePath: "/b/1"), size: 5, isChecked: false)
        ])

        let merged = SelectionTree(tree.entries + [second])

        #expect(merged.removalRequests.map(\.url.path) == ["/a/2"])
        #expect(merged.state(of: merged.id(forKey: "a")!) == .mixed)
        #expect(merged.isLocked(merged.id(forKey: "/a/3")!))
        #expect(merged.totalSize == 75)
        #expect(merged.unlockedSize == 35)
    }
}
