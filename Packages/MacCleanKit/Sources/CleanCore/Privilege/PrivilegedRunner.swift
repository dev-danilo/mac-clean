import Foundation
import SystemTools

public struct PrivilegedRunner: Sendable {
    private enum Plan {
        case shell(String)
        case refused(GuardReason)
    }

    private let policy: RemovalPolicy
    private let userTrash: URL
    private let scriptRunner: any AppleScriptRunning

    private let startup: StartupScript?

    public init(policy: RemovalPolicy, userTrash: URL, startup: StartupLocations? = nil) {
        self.init(policy: policy, userTrash: userTrash, startup: startup, scriptRunner: OSAScriptRunner())
    }

    init(policy: RemovalPolicy, userTrash: URL, startup: StartupLocations? = nil, scriptRunner: any AppleScriptRunning) {
        self.startup = startup.map { StartupScript(locations: $0) }
        self.policy = policy
        self.userTrash = NormalizedPath(resolving: userTrash)?.url ?? userTrash
        self.scriptRunner = scriptRunner
    }

    @concurrent
    func run(_ commands: [PrivilegedCommand], prompt: String) async throws(AppleScriptError) -> [PrivilegedResult] {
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

    func moveToTrash(_ requests: [RemovalRequest], prompt: String) async -> [RemovalReport.Entry] {
        do {
            let results = try await run(requests.map { .moveToTrash($0.url) }, prompt: prompt)
            return zip(requests, results).map { request, result in
                RemovalReport.Entry(request: request, outcome: Self.outcome(of: result.outcome))
            }
        } catch {
            return requests.entries(with: RemovalOutcome(scriptError: error))
        }
    }

    private static func outcome(of outcome: PrivilegedResult.Outcome) -> RemovalOutcome {
        switch outcome {
        case .succeeded: .removed
        case .failed(_, let message): .failed(message)
        case .refused(let reason): .refused(reason)
        case .notReported: .interrupted
        }
    }

    private func plan(for command: PrivilegedCommand, reservedNames: inout Set<String>) -> Plan {
        switch command {
        case .moveToTrash(let url):
            switch policy.verdict(for: url) {
            case .refused(let reason):
                return .refused(reason)
            case .allowed(let source):
                let destination = TrashDestination.unique(for: source, in: userTrash, reservedNames: &reservedNames)
                return .shell(Self.moveCommand(source: source, destination: destination, trash: userTrash))
            }
        case .tuneUp(let task):
            guard let command = TuneUpCommand.privileged(task) else { return .refused(.invalidPath) }
            return .shell(command)
        case .trashStartup(let target):
            guard let startup, !target.isApple else { return .refused(.invalidPath) }
            return screened(target.plist, in: startup.locations.folder(target.folder)) { source in
                let destination = TrashDestination.unique(for: source, in: userTrash, reservedNames: &reservedNames)
                let move = Self.moveCommand(source: source, destination: destination, trash: userTrash)
                guard target.wasLoaded, let label = target.serviceLabel else { return move }
                return startup.unloading(label, source: source, folder: target.folder, then: move)
            }
        case .parkStartup(let target):
            guard let startup, !target.isApple else { return .refused(.invalidPath) }
            return screened(target.plist, in: startup.locations.folder(target.folder)) { source in
                startup.park(source: source, label: target.serviceLabel, folder: target.folder, wasLoaded: target.wasLoaded)
            }
        case .restoreStartup(let target):
            guard let startup, !target.isApple else { return .refused(.invalidPath) }
            let destination = startup.locations.folder(target.folder).appending(path: target.plist.lastPathComponent)
            let parking = startup.locations.parkingFolder(target.folder, wasLoaded: target.wasLoaded)
            guard Self.isPlist(target.plist, directlyIn: parking) else { return .refused(.invalidPath) }
            if case .refused(let reason) = policy.verdict(for: destination) {
                return .refused(reason)
            }
            let parked = (NormalizedPath(resolving: parking)?.url ?? parking).appending(path: target.plist.lastPathComponent)
            return .shell(startup.restore(parked: parked, folder: target.folder, wasLoaded: target.wasLoaded))
        }
    }

    private func screened(_ plist: URL, in folder: URL, _ command: (URL) -> String) -> Plan {
        guard Self.isPlist(plist, directlyIn: folder) else { return .refused(.invalidPath) }
        switch policy.verdict(for: plist) {
        case .refused(let reason):
            return .refused(reason)
        case .allowed(let source):
            return .shell(command(source))
        }
    }

    static func isPlist(_ url: URL, directlyIn folder: URL) -> Bool {
        url.pathExtension == "plist" && url.deletingLastPathComponent().plainPath == folder.plainPath
    }

    private static func moveCommand(source: URL, destination: URL, trash: URL) -> String {
        let folder = ShellQuote.quote(source.deletingLastPathComponent().plainPath)
        let name = ShellQuote.quote(source.lastPathComponent)
        let trashFolder = ShellQuote.quote(trash.plainPath)
        let target = ShellQuote.quote(destination.lastPathComponent)
        let pickUp = "cd -P -- \(folder) && [ \"$(/bin/pwd -P)\" = \(folder) ] && /bin/mv -n -- ./\(name) \"$stage/item\""
        let dropOff = "cd -P -- \(trashFolder) && [ \"$(/bin/pwd -P)\" = \(trashFolder) ] && /bin/mv -h -n -- \"$stage/item\" ./\(target)"
        return "stage=$(/usr/bin/mktemp -d /private/var/tmp/macclean.XXXXXX) && { ( \(pickUp) ) || { /bin/rmdir \"$stage\"; false; }; }"
            + " && { ( \(dropOff) ) && /bin/rmdir \"$stage\" || { echo \"Left in $stage\"; false; }; }"
    }

    private static func reportingLine(index: Int, command: String) -> String {
        "o=$( { \(command) ; } 2>&1 ); s=$?; printf '%s\\t%s\\t%s\\n' \(index) \"$s\" \"$(printf '%s' \"$o\" | /usr/bin/tail -n 1 | /usr/bin/tr '\\t' ' ')\""
    }

    private static func parse(_ output: String) -> [Int: PrivilegedResult.Outcome] {
        IndexedScriptOutput.parse(output).mapValues { line in
            line.code == 0 ? .succeeded : .failed(status: Int32(clamping: line.code), message: line.message)
        }
    }
}
