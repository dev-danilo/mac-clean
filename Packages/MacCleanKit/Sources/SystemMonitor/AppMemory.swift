public struct ProcessMemory: Equatable, Sendable {
    public let pid: Int32
    public let path: String
    public let bytes: UInt64

    public init(pid: Int32, path: String, bytes: UInt64) {
        self.pid = pid
        self.path = path
        self.bytes = bytes
    }
}

public struct MeasuredApp: Equatable, Sendable {
    public let pid: Int32
    public let bundlePath: String

    public init(pid: Int32, bundlePath: String) {
        self.pid = pid
        self.bundlePath = bundlePath
    }
}

public struct AppMemory: Equatable, Sendable, Identifiable {
    public let pid: Int32
    public let bytes: UInt64

    public init(pid: Int32, bytes: UInt64) {
        self.pid = pid
        self.bytes = bytes
    }

    public var id: Int32 { pid }

    public static func ranking(of apps: [MeasuredApp], processes: [ProcessMemory], limit: Int) -> [AppMemory] {
        var totals: [Int32: UInt64] = [:]
        for process in processes {
            let owner = apps.first { $0.pid == process.pid }
                ?? apps
                    .filter { process.path.hasPrefix($0.bundlePath + "/") }
                    .max { $0.bundlePath.count < $1.bundlePath.count }
            if let owner {
                totals[owner.pid, default: 0] += process.bytes
            }
        }
        return totals
            .map { AppMemory(pid: $0.key, bytes: $0.value) }
            .sorted { ($0.bytes, $1.pid) > ($1.bytes, $0.pid) }
            .prefix(limit)
            .map(\.self)
    }
}
