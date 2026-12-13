final class MappedNames {
    private let shift: Int
    private let chunkSize: Int
    private var chunks: [MappedChunk<UInt8>] = []

    init(chunkShift: Int = 24) {
        shift = chunkShift
        chunkSize = 1 << chunkShift
    }

    func append(_ bytes: ArraySlice<UInt8>) -> UInt32 {
        precondition(bytes.count <= chunkSize, "name of \(bytes.count) bytes does not fit a chunk")
        if chunks.isEmpty || chunks[chunks.count - 1].count + bytes.count > chunkSize {
            chunks.append(MappedChunk(capacity: chunkSize))
        }
        let chunk = chunks[chunks.count - 1]
        let location = UInt32((chunks.count - 1) << shift + chunk.count)
        bytes.withUnsafeBufferPointer { source in
            if let address = source.baseAddress {
                (chunk.base + chunk.count).update(from: address, count: source.count)
            }
        }
        chunk.count += bytes.count
        return location
    }

    func withBytes<Result>(at location: UInt32, length: Int, _ body: (UnsafeBufferPointer<UInt8>) -> Result) -> Result {
        let chunk = chunks[Int(location) >> shift]
        let offset = Int(location) & (chunkSize - 1)
        precondition(offset + length <= chunk.count, "name outside its chunk")
        return body(UnsafeBufferPointer(start: chunk.base + offset, count: length))
    }
}
