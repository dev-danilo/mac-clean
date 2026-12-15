actor MeasureGate {
    private var available: Int
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(slots: Int) {
        available = max(slots, 1)
    }

    func acquire() async {
        if available > 0 {
            available -= 1
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    func release() {
        if waiting.isEmpty {
            available += 1
        } else {
            waiting.removeFirst().resume()
        }
    }
}
