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

    public func url(of path: [NodeID]) -> URL {
        path.reduce(rootURL) { url, id in url.appending(path: name(of: id)) }
    }
}
