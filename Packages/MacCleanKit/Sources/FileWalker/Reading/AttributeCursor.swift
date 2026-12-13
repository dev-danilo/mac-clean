import Darwin

struct AttributeCursor {
    private let base: UnsafeRawPointer
    private(set) var offset = 0

    init(_ base: UnsafeRawPointer) {
        self.base = base
    }

    var position: UnsafeRawPointer {
        base + offset
    }

    mutating func read<Value: BitwiseCopyable>(_ type: Value.Type) -> Value {
        let value = base.loadUnaligned(fromByteOffset: offset, as: type)
        offset += MemoryLayout<Value>.size
        return value
    }

    mutating func readSeconds() -> Int64 {
        Int64(read(timespec.self).tv_sec)
    }
}
