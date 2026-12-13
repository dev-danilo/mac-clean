import Darwin

final class MappedChunk<Element: BitwiseCopyable> {
    let base: UnsafeMutablePointer<Element>
    let capacity: Int
    var count = 0

    init(capacity: Int) {
        let byteCount = capacity * MemoryLayout<Element>.stride
        let region = mmap(nil, byteCount, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0)
        guard let region, region != MAP_FAILED else {
            fatalError("mmap of \(byteCount) bytes failed with errno \(errno)")
        }
        base = region.bindMemory(to: Element.self, capacity: capacity)
        self.capacity = capacity
    }

    deinit {
        munmap(base, capacity * MemoryLayout<Element>.stride)
    }
}
