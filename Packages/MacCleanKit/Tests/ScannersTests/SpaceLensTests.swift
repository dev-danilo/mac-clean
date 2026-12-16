import FileWalker
import Foundation
import Testing
@testable import Scanners

@Suite("Space Lens")
struct SpaceLensTests {
    let map = SpaceMap(
        trail: [],
        focus: SpaceMap.Entry(name: "home", size: 1000, isDirectory: true, children: [
            SpaceMap.Entry(name: "big", size: 500, isDirectory: true, children: [
                SpaceMap.Entry(name: "inside", size: 250)
            ]),
            SpaceMap.Entry(name: "half", size: 499),
            SpaceMap.Entry(name: "tiny", size: 1)
        ], omittedCount: 3, omittedSize: 0),
        items: 4,
        totalBytes: 1000
    )

    @Test("Arcs are proportional and children stay inside the parent")
    func proportions() {
        let layout = SunburstLayout(map: map)
        #expect(layout.rings[0].map(\.name) == ["big", "half"])
        #expect(layout.rings[0].map(\.start) == [0, 0.5])
        #expect(layout.rings[1].map(\.trail) == [["big", "inside"]])
        #expect(layout.rings[1][0].end == 0.25)
    }

    @Test("Small and omitted items are grouped")
    func grouping() {
        let layout = SunburstLayout(map: map, smallestSweep: 0.3)
        #expect(layout.rings[0].map(\.name) == ["big", "half"])
        let grouped = SunburstLayout(
            map: SpaceMap(
                trail: ["a"],
                focus: SpaceMap.Entry(name: "a", size: 100, isDirectory: true, children: [SpaceMap.Entry(name: "b", size: 60)], omittedCount: 5, omittedSize: 40),
                items: 6,
                totalBytes: 100
            )
        )
        #expect(grouped.rings[0].map(\.isOther) == [false, true])
        #expect(grouped.rings[0][1].size == 40)
    }

    @Test("Finds the arc under a point, clockwise from the top")
    func hitTesting() {
        let layout = SunburstLayout(map: map)
        #expect(layout.arc(x: 40, y: -1, radius: 100)?.name == "big")
        #expect(layout.arc(x: -40, y: 0, radius: 100)?.name == "half")
        #expect(layout.arc(x: 40, y: -40, radius: 100)?.name == "inside")
        #expect(layout.arc(x: 0, y: 0, radius: 100) == nil)
        #expect(layout.arc(x: 200, y: 0, radius: 100) == nil)
    }

    @Test("A package arc is not a folder to open")
    func packages() {
        let layout = SunburstLayout(map: SpaceMap(
            trail: [],
            focus: SpaceMap.Entry(name: "a", size: 10, isDirectory: true, children: [
                SpaceMap.Entry(name: "X.app", size: 10, isDirectory: true, isPackage: true)
            ]),
            items: 1,
            totalBytes: 10
        ))
        #expect(layout.rings[0].map(\.isDirectory) == [false])
    }

    @Test("An item replaced by another of the same name is not the same item")
    func identity() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "SpaceLens-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let item = folder.appending(path: "item")
        try Data([1]).write(to: item)
        let first = try #require(ItemIdentity(of: item))
        #expect(ItemIdentity(of: item) == first)
        try FileManager.default.moveItem(at: item, to: folder.appending(path: "old"))
        try Data([1]).write(to: item)
        #expect(ItemIdentity(of: item) != first)
    }

    @Test("A mark covers what is inside it, so nothing counts twice")
    func marks() {
        var marks = SpaceMarks()
        marks.mark(["a", "b"], size: 10)
        marks.mark(["a", "c"], size: 5)
        marks.mark(["a"], size: 100)
        marks.mark(["a", "b"], size: 10)
        #expect(marks.trails == [["a"]])
        #expect(marks.bytes == 100)
        #expect(marks.isInsideMarked(["a", "b"]))
        #expect(!marks.isInsideMarked(["a"]))
        marks.mark([], size: 1000)
        #expect(marks.count == 1)
    }
}
