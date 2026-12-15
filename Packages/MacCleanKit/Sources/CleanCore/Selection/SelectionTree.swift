import Foundation

public struct SelectionTree<Payload: Sendable>: Sendable {
    public typealias NodeID = Int

    private struct Node: Sendable {
        let key: String
        let payload: Payload
        let url: URL?
        var size: UInt64
        let parent: NodeID?
        var children: Range<NodeID> = 0..<0
        var isLocked: Bool
        var containsLocked: Bool
        var state: CheckState
        var selectableChildren = 0
        var checkedChildren = 0
        var mixedChildren = 0
    }

    private var nodes: [Node]
    private let idsByKey: [String: NodeID]
    public let roots: Range<NodeID>

    public init(_ entries: [SelectionEntry<Payload>]) {
        var nodes: [Node] = []
        var pending: [(entry: SelectionEntry<Payload>, inheritsCheck: Bool, inheritsLock: Bool)] = []
        for entry in entries {
            nodes.append(Self.node(for: entry, parent: nil, inheritsCheck: false, inheritsLock: false))
            pending.append((entry, entry.isChecked, entry.isLocked))
        }
        var next = 0
        while next < pending.count {
            let (entry, inheritsCheck, inheritsLock) = pending[next]
            let start = nodes.count
            for child in entry.children {
                nodes.append(Self.node(for: child, parent: next, inheritsCheck: inheritsCheck, inheritsLock: inheritsLock))
                pending.append((child, inheritsCheck || child.isChecked, inheritsLock || child.isLocked))
            }
            nodes[next].children = start..<nodes.count
            next += 1
        }
        for id in nodes.indices.reversed() where !nodes[id].children.isEmpty {
            Self.summarize(id, in: &nodes)
        }
        self.nodes = nodes
        roots = 0..<entries.count
        var idsByKey: [String: NodeID] = [:]
        idsByKey.reserveCapacity(nodes.count)
        for (id, node) in nodes.enumerated() {
            idsByKey[node.key] = id
        }
        self.idsByKey = idsByKey
    }

    public var nodeCount: Int {
        nodes.count
    }

    public var totalSize: UInt64 {
        roots.lazy.map { nodes[$0].size }.saturatingSum()
    }

    public var unlockedSize: UInt64 {
        nodes.lazy.filter { $0.children.isEmpty && !$0.isLocked }.map(\.size).saturatingSum()
    }

    public func id(forKey key: String) -> NodeID? {
        idsByKey[key]
    }

    public func key(of id: NodeID) -> String {
        nodes[id].key
    }

    public func payload(of id: NodeID) -> Payload {
        nodes[id].payload
    }

    public func url(of id: NodeID) -> URL? {
        nodes[id].url
    }

    public func size(of id: NodeID) -> UInt64 {
        nodes[id].size
    }

    public func state(of id: NodeID) -> CheckState {
        nodes[id].state
    }

    public func isLocked(_ id: NodeID) -> Bool {
        nodes[id].isLocked
    }

    public func children(of id: NodeID) -> Range<NodeID> {
        nodes[id].children
    }

    public mutating func setChecked(_ checked: Bool, for id: NodeID) {
        guard !nodes[id].isLocked else { return }
        let previous = nodes[id].state
        apply(checked ? .checked : .unchecked, toSubtreeOf: id)
        propagate(from: id, previous: previous)
    }

    public mutating func toggle(_ id: NodeID) {
        setChecked(nodes[id].state != .checked, for: id)
    }

    public mutating func setAll(_ checked: Bool) {
        for root in roots {
            setChecked(checked, for: root)
        }
    }

    public var removalRequests: [RemovalRequest] {
        var requests: [RemovalRequest] = []
        var stack = Array(roots.reversed())
        while let id = stack.popLast() {
            let node = nodes[id]
            switch (node.state, node.url) {
            case (.unchecked, _):
                continue
            case (.checked, let url?) where !node.containsLocked:
                requests.append(RemovalRequest(url: url, allocatedSize: node.size))
            default:
                stack.append(contentsOf: node.children.reversed())
            }
        }
        return requests
    }

    public var selection: SelectionSummary {
        let requests = removalRequests
        return SelectionSummary(bytes: requests.lazy.map(\.allocatedSize).saturatingSum(), count: requests.count)
    }

    public var entries: [SelectionEntry<Payload>] {
        roots.compactMap { entry(for: $0, skipping: []) }
    }

    public func removing(_ ids: some Sequence<NodeID>) -> SelectionTree {
        let removed = Set(ids)
        return SelectionTree(roots.compactMap { entry(for: $0, skipping: removed) })
    }

    public func removingItems(at urls: some Sequence<URL>) -> SelectionTree {
        let paths = Set(urls.map(Self.pathKey))
        return removing(nodes.indices.filter { id in nodes[id].url.map { paths.contains(Self.pathKey($0)) } ?? false })
    }

    private func entry(for id: NodeID, skipping removed: Set<NodeID>) -> SelectionEntry<Payload>? {
        guard !removed.contains(id) else { return nil }
        let node = nodes[id]
        let children = node.children.compactMap { entry(for: $0, skipping: removed) }
        if !node.children.isEmpty && children.isEmpty {
            return nil
        }
        return SelectionEntry(
            key: node.key,
            payload: node.payload,
            url: node.url,
            size: node.children.isEmpty ? node.size : 0,
            isChecked: node.children.isEmpty && node.state == .checked,
            isLocked: node.children.isEmpty && node.isLocked,
            children: children
        )
    }

    private mutating func apply(_ state: CheckState, toSubtreeOf id: NodeID) {
        var stack = [id]
        while let current = stack.popLast() {
            guard !nodes[current].isLocked else { continue }
            nodes[current].state = state
            nodes[current].checkedChildren = state == .checked ? nodes[current].selectableChildren : 0
            nodes[current].mixedChildren = 0
            stack.append(contentsOf: nodes[current].children)
        }
    }

    private mutating func propagate(from id: NodeID, previous: CheckState) {
        var child = id
        var childPrevious = previous
        while let parent = nodes[child].parent {
            let childCurrent = nodes[child].state
            guard childCurrent != childPrevious else { return }
            Self.count(childPrevious, in: &nodes[parent], by: -1)
            Self.count(childCurrent, in: &nodes[parent], by: 1)
            childPrevious = nodes[parent].state
            nodes[parent].state = Self.derivedState(of: nodes[parent])
            child = parent
        }
    }

    private static func node(
        for entry: SelectionEntry<Payload>,
        parent: NodeID?,
        inheritsCheck: Bool,
        inheritsLock: Bool
    ) -> Node {
        let isLocked = inheritsLock || entry.isLocked
        return Node(
            key: entry.key,
            payload: entry.payload,
            url: entry.url,
            size: entry.children.isEmpty ? entry.size : 0,
            parent: parent,
            isLocked: isLocked,
            containsLocked: isLocked,
            state: !isLocked && (inheritsCheck || entry.isChecked) ? .checked : .unchecked
        )
    }

    private static func summarize(_ id: NodeID, in nodes: inout [Node]) {
        var size: UInt64 = 0
        var node = nodes[id]
        for child in node.children {
            let childNode = nodes[child]
            size = size.saturatingAdding(childNode.size)
            node.containsLocked = node.containsLocked || childNode.containsLocked
            guard !childNode.isLocked else { continue }
            node.selectableChildren += 1
            count(childNode.state, in: &node, by: 1)
        }
        node.size = size
        node.isLocked = node.isLocked || node.selectableChildren == 0
        node.state = node.isLocked ? .unchecked : derivedState(of: node)
        nodes[id] = node
    }

    private static func count(_ state: CheckState, in node: inout Node, by delta: Int) {
        switch state {
        case .checked: node.checkedChildren += delta
        case .mixed: node.mixedChildren += delta
        case .unchecked: break
        }
    }

    private static func derivedState(of node: Node) -> CheckState {
        if node.checkedChildren == node.selectableChildren {
            return .checked
        }
        return node.checkedChildren == 0 && node.mixedChildren == 0 ? .unchecked : .mixed
    }

    private static func pathKey(_ url: URL) -> String {
        url.standardizedFileURL.path(percentEncoded: false)
    }
}
