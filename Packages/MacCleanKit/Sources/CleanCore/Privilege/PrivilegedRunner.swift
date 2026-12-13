import Foundation

public struct PrivilegedRunner: Sendable {
    private enum Plan {
        case shell(String)
        case refused(GuardReason)
    }

    private let policy: RemovalPolicy
    private let userTrash: URL
    private let scriptRunner: any AppleScriptRunning

    public init(policy: RemovalPolicy, userTrash: URL, scriptRunner: any AppleScriptRunning = OSAScriptRunner()) {
        self.policy = policy
        self.userTrash = userTrash
        self.scriptRunner = scriptRunner
    }

    public func run(_ commands: [PrivilegedCommand], prompt: String) async throws(AppleScriptError) -> [PrivilegedResult] {
        var reservedNames = Set<String>()
        let plans = commands.map { plan(for: $0, reservedNames: &reservedNames) }
        let lines = plans.enumerated().compactMap { index, plan -> String? in
            guard case .shell(let command) = plan else { return nil }
            return Self.reportingLine(index: index, command: command)
        }

        var reported: [Int: PrivilegedResult.Outcome] = [:]
        if !lines.isEmpty {
            let source = "do shell script \(AppleScriptLiteral.quote(lines.joined(separator: "\n")))"
                + " with prompt \(AppleScriptLiteral.quote(prompt))"
                + " with administrator privileges without altering line endings"
            reported = Self.parse(try await scriptRunner.run(source))
        }

        return zip(commands, plans).enumerated().map { index, pair in
            let (command, plan) = pair
            switch plan {
            case .refused(let reason):
                return PrivilegedResult(command: command, outcome: .refused(reason))
            case .shell:
                return PrivilegedResult(command: command, outcome: reported[index] ?? .notReported)
            }
        }
    }

    private func plan(for command: PrivilegedCommand, reservedNames: inout Set<String>) -> Plan {
        if let fixed = command.fixedShellCommand {
            return .shell(fixed)
        }
        guard case .moveToTrash(let url) = command else { return .refused(.invalidPath) }
        switch policy.verdict(for: url) {
        case .refused(let reason):
            return .refused(reason)
        case .allowed(let source):
            let destination = TrashDestination.unique(for: source, in: userTrash, reservedNames: &reservedNames)
            let quotedSource = ShellQuote.quote(source.path(percentEncoded: false))
            let quotedDestination = ShellQuote.quote(destination.path(percentEncoded: false))
            return .shell("[ ! -e \(quotedDestination) ] && [ ! -L \(quotedDestination) ] && /bin/mv -- \(quotedSource) \(quotedDestination)")
        }
    }

    private static func reportingLine(index: Int, command: String) -> String {
        "o=$( { \(command) ; } 2>&1 ); s=$?; printf '%s\\t%s\\t%s\\n' \(index) \"$s\" \"$(printf '%s' \"$o\" | /usr/bin/tail -n 1 | /usr/bin/tr '\\t' ' ')\""
    }

    private static func parse(_ output: String) -> [Int: PrivilegedResult.Outcome] {
        var outcomes: [Int: PrivilegedResult.Outcome] = [:]
        for line in output.split(separator: "\n") {
            let fields = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard fields.count >= 2, let index = Int(fields[0]), let status = Int32(fields[1]) else { continue }
            let message = fields.count == 3 ? String(fields[2]) : ""
            outcomes[index] = status == 0 ? .succeeded : .failed(status: status, message: message)
        }
        return outcomes
    }
}
