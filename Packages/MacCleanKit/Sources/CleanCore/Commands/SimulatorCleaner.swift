import Foundation
import SystemTools

struct SimulatorCleaner: Sendable {
    private let policy: RemovalPolicy
    private let locateTools: @Sendable () async -> DeveloperTools
    private let runner: any ToolRunning

    init(policy: RemovalPolicy, runner: any ToolRunning = ToolRunner(), locateTools: @escaping @Sendable () async -> DeveloperTools) {
        self.policy = policy
        self.runner = runner
        self.locateTools = locateTools
    }

    func delete(_ requests: [RemovalRequest], progress: @Sendable (RemovalProgress) -> Void) async -> [RemovalReport.Entry] {
        let tools = await locateTools()
        guard let simctl = tools.simctl else { return requests.entries(with: .missingDeveloperTools) }
        guard let current = await SimulatorList.unavailableDevices(using: runner, tools: tools) else {
            return requests.entries(with: .changedSinceScan)
        }
        let unavailable = Set(current.map { $0.identifier.lowercased() })
        var entries: [RemovalReport.Entry] = []
        for (index, request) in requests.enumerated() {
            progress(RemovalProgress(completed: index, total: requests.count, current: request))
            entries.append(RemovalReport.Entry(
                request: request,
                outcome: await delete(request, unavailable: unavailable, simctl: simctl, environment: tools.simulatorEnvironment)
            ))
        }
        return entries
    }

    private func delete(_ request: RemovalRequest, unavailable: Set<String>, simctl: URL, environment: [String: String]) async -> RemovalOutcome {
        guard !Task.isCancelled else { return .cancelled }
        if case .refused(let reason) = policy.verdict(for: request.url) {
            return .refused(reason)
        }
        let identifier = request.url.lastPathComponent
        guard SimulatorList.isDeviceIdentifier(identifier), unavailable.contains(identifier.lowercased()) else {
            return .changedSinceScan
        }
        do {
            return RemovalOutcome(try await runner.run(ToolInvocation(simctl, ["delete", identifier], environment: environment, timeout: .seconds(120))))
        } catch {
            return RemovalOutcome(toolError: error)
        }
    }
}
