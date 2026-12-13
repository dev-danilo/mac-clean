import Foundation

public struct FinderTrash: Sendable {
    private static let cancelledCode = "-128"

    private let policy: RemovalPolicy
    private let scriptRunner: any AppleScriptRunning

    public init(policy: RemovalPolicy, scriptRunner: any AppleScriptRunning = OSAScriptRunner()) {
        self.policy = policy
        self.scriptRunner = scriptRunner
    }

    public func moveToTrash(_ requests: [RemovalRequest]) async throws(AppleScriptError) -> RemovalReport {
        let verdicts = requests.map { policy.verdict(for: $0.url) }
        let blocks = verdicts.enumerated().compactMap { index, verdict -> String? in
            guard case .allowed(let location) = verdict else { return nil }
            return Self.block(index: index, location: location)
        }

        var reported: [Int: RemovalOutcome] = [:]
        if !blocks.isEmpty {
            let source = (["set outcomeReport to \"\""] + blocks + ["return outcomeReport"]).joined(separator: "\n")
            reported = Self.parse(try await scriptRunner.run(source))
        }

        return RemovalReport(entries: zip(requests, verdicts).enumerated().map { index, pair in
            let (request, verdict) = pair
            switch verdict {
            case .refused(let reason):
                return RemovalReport.Entry(request: request, outcome: .refused(reason))
            case .allowed:
                return RemovalReport.Entry(request: request, outcome: reported[index] ?? .failed(""))
            }
        })
    }

    private static func block(index: Int, location: URL) -> String {
        let path = AppleScriptLiteral.quote(location.path(percentEncoded: false))
        return """
        try
        set itemAlias to (POSIX file \(path)) as alias
        tell application "Finder" to delete itemAlias
        set outcomeReport to outcomeReport & "\(index)" & tab & "0" & linefeed
        on error errorMessage number errorNumber
        set outcomeReport to outcomeReport & "\(index)" & tab & (errorNumber as text) & tab & errorMessage & linefeed
        end try
        """
    }

    private static func parse(_ output: String) -> [Int: RemovalOutcome] {
        var outcomes: [Int: RemovalOutcome] = [:]
        for line in output.split(separator: "\n") {
            let fields = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard fields.count >= 2, let index = Int(fields[0]) else { continue }
            let code = String(fields[1])
            let message = fields.count == 3 ? String(fields[2]) : ""
            outcomes[index] = switch code {
            case "0": .removed
            case cancelledCode: .cancelled
            default: .failed(message)
            }
        }
        return outcomes
    }
}
