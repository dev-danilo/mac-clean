import Foundation

struct SpaceTreeBuilder {
    struct Token: Sendable {
        let node: UInt32
        let collapsed: Bool

        static let root = Token(node: 0, collapsed: false)
    }

    private let nodes = MappedStore<SpaceTreeNode>()
    private let names = MappedNames()

    init(rootName: String, rootSize: UInt64) {
        let location = names.append(ArraySlice(rootName.utf8))
        nodes.append(SpaceTreeNode(
            size: rootSize, childStart: 0, childCount: 0, nameLocation: location,
            nameLength: UInt16(clamping: rootName.utf8.count), kind: .directory, flags: []
        ))
    }

    func add(_ listing: DirectoryListing, of directory: PendingDirectory<Token>, traversal: inout Traversal<Token>) {
        let parent = Int(directory.token.node)
        if directory.token.collapsed {
            for entry in listing.entries {
                nodes[parent].size &+= traversal.count(entry) ?? 0
                _ = traversal.descend(into: entry, at: listing.path(of: entry, in: directory.path), token: directory.token)
            }
            return
        }

        let start = nodes.count
        for entry in listing.entries {
            let size = traversal.count(entry) ?? 0
            let name = listing.nameBytes(of: entry)
            let isPackage = traversal.isPackage(entry, named: name)
            let id = nodes.append(SpaceTreeNode(
                size: size, childStart: 0, childCount: 0, nameLocation: names.append(name),
                nameLength: UInt16(clamping: name.count), kind: entry.kind, flags: isPackage ? .package : []
            ))
            let token = Token(node: UInt32(id), collapsed: isPackage)
            if entry.kind == .directory && !traversal.descend(into: entry, at: listing.path(of: entry, in: directory.path), token: token) {
                nodes[id].flags.insert(.otherVolume)
            }
        }
        nodes[parent].childStart = UInt32(start)
        nodes[parent].childCount = UInt32(nodes.count - start)
    }

    func markInaccessible(_ token: Token) {
        if !token.collapsed {
            nodes[Int(token.node)].flags.insert(.inaccessible)
        }
    }

    func finish(rootURL: URL, summary: WalkSummary) -> SpaceTree {
        for id in stride(from: nodes.count - 1, through: 0, by: -1) {
            let node = nodes[id]
            guard node.childCount > 0 else { continue }
            var total = node.size
            for child in Int(node.childStart)..<Int(node.childStart + node.childCount) {
                total &+= nodes[child].size
            }
            nodes[id].size = total
        }
        return SpaceTree(rootURL: rootURL, summary: summary, nodes: nodes, names: names)
    }
}
