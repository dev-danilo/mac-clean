import CleanCore

struct CheckableTreeRow<Payload: Sendable>: Identifiable {
    let tree: SelectionTree<Payload>
    let node: SelectionTree<Payload>.NodeID

    var id: String {
        tree.key(of: node)
    }

    var children: [CheckableTreeRow]? {
        let range = tree.children(of: node)
        return range.isEmpty ? nil : range.map { CheckableTreeRow(tree: tree, node: $0) }
    }
}
