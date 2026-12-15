import Foundation

public struct SystemJunkScanner: Sendable {
    let locations: JunkLocations
    let context: JunkScanContext
    private let measurer = ItemMeasurer()

    public init(locations: JunkLocations, context: JunkScanContext) {
        self.locations = locations
        self.context = context
    }

    public func results(for categories: [JunkCategory] = JunkCategory.allCases) -> AsyncStream<JunkCategoryResult> {
        AsyncStream { continuation in
            let task = Task {
                await withTaskGroup(of: JunkCategoryResult.self) { group in
                    for category in categories {
                        group.addTask { await scan(category) }
                    }
                    for await result in group {
                        continuation.yield(result)
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func scan(_ category: JunkCategory) async -> JunkCategoryResult {
        let (candidates, notice) = await candidates(for: category)
        return JunkCategoryResult(category: category, items: await items(from: candidates), notice: notice)
    }

    private func candidates(for category: JunkCategory) async -> ([JunkCandidate], JunkNotice?) {
        switch category {
        case .appCaches: (appCaches(), nil)
        case .logs: (children(of: locations.logs, checked: true), nil)
        case .xcode: (xcode(), nil)
        case .unavailableSimulators: (await unavailableSimulators(), nil)
        case .developerCaches: (developerCaches(), nil)
        case .userCache: (userCache(), nil)
        case .aiTools: await aiTools()
        case .oldAIVersions: (oldAIVersions(), nil)
        case .incompleteDownloads: (incompleteDownloads(), nil)
        case .mailAttachments: (children(of: locations.mailDownloads, checked: false), nil)
        case .iOSUpdates: (iOSUpdates(), nil)
        case .deviceBackups: (deviceBackups(), nil)
        case .installers: (installers(), nil)
        case .buildArtifacts: (ProjectSearch(home: locations.home, now: context.now).artifacts(), nil)
        }
    }

    private func items(from candidates: [JunkCandidate]) async -> [JunkItem] {
        let visible = candidates.filter { context.isVisible($0.url) }
        let measurements = await measurer.measure(visible.map(\.url))
        return visible.compactMap { candidate -> JunkItem? in
            guard let measurement = measurements[candidate.url], measurement.isComplete, measurement.size > 0 else { return nil }
            return JunkItem(
                url: candidate.url,
                size: measurement.size,
                isChecked: candidate.isChecked && candidate.holds.isEmpty,
                detail: candidate.detail,
                removal: candidate.removal,
                holds: candidate.holds
            )
        }
        .sorted { $0.size > $1.size }
    }

    func children(of folder: URL, checked: Bool, excluding names: Set<String> = []) -> [JunkCandidate] {
        FolderListing.items(in: folder)
            .filter { !$0.isSymbolicLink && !names.contains($0.nameKey) && $0.name != ".DS_Store" }
            .map { JunkCandidate(url: $0.url, isChecked: checked) }
    }
}
