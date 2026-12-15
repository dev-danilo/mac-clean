import Foundation

public struct FinderTrash: Sendable {
    private let policy: RemovalPolicy
    private let scriptRunner: any AppleScriptRunning

    public init(policy: RemovalPolicy) {
        self.init(policy: policy, scriptRunner: OSAScriptRunner())
    }

    init(policy: RemovalPolicy, scriptRunner: any AppleScriptRunning) {
        self.policy = policy
        self.scriptRunner = scriptRunner
    }

    @concurrent
    public func moveToTrash(_ requests: [RemovalRequest]) async throws(AppleScriptError) -> RemovalReport {
        let verdicts = requests.map { request -> GuardVerdict in
            let verdict = policy.verdict(for: request.url)
            if case .allowed(let location) = verdict, Self.isSymbolicLink(location) {
                return .refused(.invalidPath)
            }
            return verdict
        }
        let blocks = verdicts.enumerated().compactMap { index, verdict -> String? in
            guard case .allowed(let location) = verdict else { return nil }
            return Self.block(index: index, location: location)
        }

        var reported: [Int: RemovalOutcome] = [:]
        if !blocks.isEmpty {
            let source = ([Self.singleLineHandler, "set outcomeReport to \"\""] + blocks + ["return outcomeReport"]).joined(separator: "\n")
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

    func moveToTrashReportingEachItem(_ requests: [RemovalRequest]) async -> [RemovalReport.Entry] {
        do {
            return try await moveToTrash(requests).entries
        } catch {
            return requests.entries(with: RemovalOutcome(scriptError: error))
        }
    }

    static let singleLineHandler = """
    on singleLine(message)
    set savedDelimiters to AppleScript's text item delimiters
    set AppleScript's text item delimiters to {linefeed, return, tab}
    set parts to text items of message
    set AppleScript's text item delimiters to " "
    set flattened to parts as text
    set AppleScript's text item delimiters to savedDelimiters
    return flattened
    end singleLine
    """

    private static func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true
    }

    private static func block(index: Int, location: URL) -> String {
        let path = AppleScriptLiteral.quote(location.plainPath)
        let folderPath = AppleScriptLiteral.quote(location.plainPath + "/")
        return """
        try
        set itemAlias to (POSIX file \(path)) as alias
        set resolvedPath to id of (POSIX path of itemAlias)
        if resolvedPath is not (id of \(path)) and resolvedPath is not (id of \(folderPath)) then error "The item changed after it was checked." number 1
        tell application "Finder" to delete itemAlias
        set outcomeReport to outcomeReport & "\(index)" & tab & "0" & linefeed
        on error errorMessage number errorNumber
        set outcomeReport to outcomeReport & "\(index)" & tab & (errorNumber as text) & tab & singleLine(errorMessage) & linefeed
        end try
        """
    }

    private static func parse(_ output: String) -> [Int: RemovalOutcome] {
        IndexedScriptOutput.parse(output).mapValues { line in
            switch line.code {
            case 0: .removed
            case AppleScriptError.userCanceledCode: .cancelled
            default: .failed(line.message)
            }
        }
    }
}
