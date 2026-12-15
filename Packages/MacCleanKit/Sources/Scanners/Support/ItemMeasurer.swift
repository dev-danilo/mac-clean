import FileWalker
import Foundation

struct ItemMeasurer: Sendable {
    private let gate: MeasureGate
    private let walker = FileWalker(options: WalkOptions(maxConcurrency: 2))

    init(slots: Int = 6) {
        gate = MeasureGate(slots: slots)
    }

    func measure(_ url: URL) async -> Measurement? {
        await gate.acquire()
        let summary = try? await walker.measure(url)
        await gate.release()
        return summary.map { Measurement(size: $0.allocatedBytes, isComplete: $0.inaccessibleDirectories == 0) }
    }

    func measure(_ urls: [URL]) async -> [URL: Measurement] {
        await withTaskGroup(of: (URL, Measurement?).self) { group in
            for url in urls {
                group.addTask { (url, await measure(url)) }
            }
            var results: [URL: Measurement] = [:]
            for await (url, measurement) in group {
                results[url] = measurement
            }
            return results
        }
    }
}
