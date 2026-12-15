import Foundation

public actor SystemMonitor {
    private let reader: any MonitorReading
    private let interval: Duration
    private var observers: [UUID: AsyncStream<MonitorSample>.Continuation] = [:]
    private var timer: Task<Void, Never>?
    private var previous: CPUTicks?

    public init(reader: any MonitorReading = KernelReader(), interval: Duration = .seconds(2)) {
        self.reader = reader
        self.interval = interval
    }

    public var isRunning: Bool {
        timer != nil
    }

    public var observerCount: Int {
        observers.count
    }

    public func samples() -> AsyncStream<MonitorSample> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<MonitorSample>.makeStream(bufferingPolicy: .bufferingNewest(1))
        observers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            Task { await self.remove(id) }
        }
        if timer == nil {
            previous = reader.cpuTicks()
            timer = Task { [weak self] in await self?.run() }
        }
        if let memory = reader.memory() {
            continuation.yield(MonitorSample(cpu: nil, memory: memory))
        }
        return stream
    }

    private func remove(_ id: UUID) {
        observers[id] = nil
        guard observers.isEmpty else { return }
        timer?.cancel()
        timer = nil
        previous = nil
    }

    private func run() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled else { return }
            tick()
        }
    }

    private func tick() {
        guard !observers.isEmpty, let memory = reader.memory() else { return }
        let current = reader.cpuTicks()
        let usage = current.flatMap { now in previous.flatMap { now.usage(since: $0) } }
        if let current {
            previous = current
        }
        let sample = MonitorSample(cpu: usage, memory: memory)
        for continuation in observers.values {
            continuation.yield(sample)
        }
    }
}
