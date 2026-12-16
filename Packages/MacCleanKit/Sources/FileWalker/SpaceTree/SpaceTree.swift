import Foundation

public struct SpaceTree: @unchecked Sendable {
    public typealias NodeID = Int

    public let rootURL: URL
    public let summary: WalkSummary
    private let nodes: MappedStore<SpaceTreeNode>
    private let names: MappedNames

    init(rootURL: URL, summary: WalkSummary, nodes: MappedStore<SpaceTreeNode>, names: MappedNames) {
        self.rootURL = rootURL
        self.summary = summary
        self.nodes = nodes
        self.names = names
    }

    public var rootID: NodeID {
        0
    }

    public var nodeCount: Int {
        nodes.count
    }

    public func name(of id: NodeID) -> String {
        let node = nodes[id]
        return names.withBytes(at: node.nameLocation, length: Int(node.nameLength)) { String(decoding: $0, as: UTF8.self) }
    }

    public func size(of id: NodeID) -> UInt64 {
        nodes[id].size
    }

    public func kind(of id: NodeID) -> EntryKind {
        nodes[id].kind
    }

    public func isPackage(_ id: NodeID) -> Bool {
        nodes[id].flags.contains(.package)
    }

    public func isInaccessible(_ id: NodeID) -> Bool {
        nodes[id].flags.contains(.inaccessible)
    }

    public func isOnOtherVolume(_ id: NodeID) -> Bool {
        nodes[id].flags.contains(.otherVolume)
    }

    public func children(of id: NodeID) -> Range<NodeID> {
        let node = nodes[id]
        let start = Int(node.childStart)
        return start..<(start + Int(node.childCount))
    }

    public func child(of id: NodeID, named name: String) -> NodeID? {
        let target = Array(name.utf8)
        return children(of: id).first { child in
            let node = nodes[child]
            return Int(node.nameLength) == target.count
                && names.withBytes(at: node.nameLocation, length: target.count) { $0.elementsEqual(target) }
        }
    }

    public func path(following trail: [String]) -> [NodeID]? {
        var id = rootID
        var path: [NodeID] = []
        for name in trail {
            guard let next = child(of: id, named: name), !nodes[next].flags.contains(.removed) else { return nil }
            path.append(next)
            id = next
        }
        return path
    }

    public func remove(at trail: [String]) {
        guard !trail.isEmpty, let path = path(following: trail), let target = path.last else { return }
        let size = nodes[target].size
        for id in [rootID] + path {
            nodes[id].size -= min(size, nodes[id].size)
        }
        nodes[target].flags.insert(.removed)
    }

    public func map(at trail: [String], limits: SpaceMap.Limits = SpaceMap.Limits()) -> SpaceMap {
        var reached: [String] = []
        var id = rootID
        for name in trail {
            guard let next = child(of: id, named: name), !nodes[next].flags.contains(.removed) else { break }
            reached.append(name)
            id = next
        }
        let smallest = UInt64(Double(nodes[id].size) * limits.smallestShare)
        return SpaceMap(
            trail: reached,
            focus: entry(id, depth: 0, smallest: smallest, limits: limits),
            items: summary.items,
            totalBytes: nodes[rootID].size
        )
    }

    private func entry(_ id: NodeID, depth: Int, smallest: UInt64, limits: SpaceMap.Limits) -> SpaceMap.Entry {
        let node = nodes[id]
        var kept: [NodeID] = []
        var omittedCount = 0
        var omittedSize: UInt64 = 0
        if depth < limits.depth {
            let present = children(of: id).filter { !nodes[$0].flags.contains(.removed) && (nodes[$0].size > 0 || isInaccessible($0)) }
            let limit = depth == 0 ? limits.listed : limits.nested
            for child in present.sorted(by: { nodes[$0].size > nodes[$1].size }) {
                if kept.count < limit && (depth == 0 || (nodes[child].size >= smallest || isInaccessible(child))) {
                    kept.append(child)
                } else {
                    omittedCount += 1
                    omittedSize &+= nodes[child].size
                }
            }
        }
        return SpaceMap.Entry(
            name: name(of: id),
            size: node.size,
            isDirectory: node.kind == .directory,
            isPackage: isPackage(id),
            isInaccessible: isInaccessible(id),
            children: kept.map { entry($0, depth: depth + 1, smallest: smallest, limits: limits) },
            omittedCount: omittedCount,
            omittedSize: omittedSize
        )
    }

    public func url(of path: [NodeID]) -> URL {
        path.reduce(rootURL) { url, id in url.appending(path: name(of: id)) }
    }
}
