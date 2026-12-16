import Foundation

struct SpaceTreeBuilder {
    struct Token: Sendable {
        let ancestry: [UInt32]
        let collapsed: Bool

        static let root = Token(ancestry: [0], collapsed: false)

        var node: Int {
            Int(ancestry[ancestry.count - 1])
        }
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
        let token = directory.token
        var added: UInt64 = 0
        if token.collapsed {
            for entry in listing.entries {
                added &+= traversal.count(entry) ?? 0
                _ = traversal.descend(into: entry, at: listing.path(of: entry, in: directory.path), token: token)
            }
            grow(token.ancestry, by: added)
            return
        }

        let start = nodes.count
        for entry in listing.entries {
            let size = traversal.count(entry) ?? 0
            added &+= size
            let name = listing.nameBytes(of: entry)
            let isPackage = traversal.isPackage(entry, named: name)
            let id = nodes.append(SpaceTreeNode(
                size: size, childStart: 0, childCount: 0, nameLocation: names.append(name),
                nameLength: UInt16(clamping: name.count), kind: entry.kind, flags: isPackage ? .package : []
            ))
            guard entry.kind == .directory else { continue }
            let child = Token(ancestry: token.ancestry + [UInt32(id)], collapsed: isPackage)
            if !traversal.descend(into: entry, at: listing.path(of: entry, in: directory.path), token: child) {
                nodes[id].flags.insert(.otherVolume)
            }
        }
        nodes[token.node].childStart = UInt32(start)
        nodes[token.node].childCount = UInt32(nodes.count - start)
        grow(token.ancestry, by: added)
    }

    func markInaccessible(_ token: Token) {
        if !token.collapsed {
            nodes[token.node].flags.insert(.inaccessible)
        }
    }

    func tree(rootURL: URL, summary: WalkSummary) -> SpaceTree {
        SpaceTree(rootURL: rootURL, summary: summary, nodes: nodes, names: names)
    }

    private func grow(_ ancestry: [UInt32], by size: UInt64) {
        for id in ancestry {
            nodes[Int(id)].size &+= size
        }
    }
}
