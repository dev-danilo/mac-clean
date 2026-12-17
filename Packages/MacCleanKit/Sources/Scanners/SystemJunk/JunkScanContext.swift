import Foundation
import SystemTools

public struct JunkScanContext: Sendable {
    public let openApps: OpenApps
    public let installedApps: [InstalledApp]
    public let processes: ProcessSnapshot
    public let tools: DeveloperTools
    public let runner: any ToolRunning
    public let isVisible: @Sendable (URL) -> Bool
    public let now: Date

    public init(
        openApps: OpenApps,
        installedApps: [InstalledApp],
        processes: ProcessSnapshot,
        tools: DeveloperTools,
        runner: any ToolRunning = ToolRunner(),
        isVisible: @escaping @Sendable (URL) -> Bool,
        now: Date = .now
    ) {
        self.openApps = openApps
        self.installedApps = installedApps
        self.processes = processes
        self.tools = tools
        self.runner = runner
        self.isVisible = isVisible
        self.now = now
    }

    func replacing(openApps: OpenApps) -> JunkScanContext {
        JunkScanContext(
            openApps: openApps,
            installedApps: installedApps,
            processes: processes,
            tools: tools,
            runner: runner,
            isVisible: isVisible,
            now: now
        )
    }

    @concurrent
    public static func current(
        home: URL,
        openApps: OpenApps,
        xcodeCandidates: [URL],
        isVisible: @escaping @Sendable (URL) -> Bool
    ) async -> JunkScanContext {
        JunkScanContext(
            openApps: openApps,
            installedApps: AppInventory(folders: AppInventory.standardFolders(home: home)).scan(),
            processes: ProcessSnapshot.capture(),
            tools: await DeveloperTools.locate(xcodeCandidates: xcodeCandidates),
            isVisible: isVisible
        )
    }
}
