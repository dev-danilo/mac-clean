final class MappedStore<Element: BitwiseCopyable> {
    private let shift: Int
    private let mask: Int
    private var chunks: [MappedChunk<Element>] = []
    private(set) var count = 0

    init(chunkShift: Int = 20) {
        shift = chunkShift
        mask = (1 << chunkShift) - 1
    }

    @discardableResult
    func append(_ element: Element) -> Int {
        if count & mask == 0 {
            chunks.append(MappedChunk(capacity: 1 << shift))
        }
        let chunk = chunks[chunks.count - 1]
        (chunk.base + chunk.count).initialize(to: element)
        chunk.count += 1
        count += 1
        return count - 1
    }

    subscript(index: Int) -> Element {
        get {
            precondition(index >= 0 && index < count, "node \(index) outside 0..<\(count)")
            return chunks[index >> shift].base[index & mask]
        }
        set {
            precondition(index >= 0 && index < count, "node \(index) outside 0..<\(count)")
            chunks[index >> shift].base[index & mask] = newValue
        }
    }
}
