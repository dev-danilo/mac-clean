import Foundation
import SystemTools

struct LaunchControl: Sendable {
    static let executable = URL(filePath: "/bin/launchctl")

    private let runner: any ToolRunning

    init(runner: any ToolRunning) {
        self.runner = runner
    }

    func isLoaded(_ label: String, domain: String, from plist: URL) async -> Bool {
        guard let output = try? await runner.run(ToolInvocation(Self.executable, ["print", "\(domain)/\(label)"])), output.succeeded else {
            return false
        }
        guard let expected = NormalizedPath(resolving: plist) else { return false }
        return output.standardOutput.split(whereSeparator: \.isNewline).contains { line in
            let text = line.trimmingCharacters(in: .whitespaces)
            guard text.hasPrefix("path = ") else { return false }
            return NormalizedPath(resolving: URL(filePath: String(text.dropFirst(7))))?.isSameItem(as: expected) == true
        }
    }

    func bootout(_ label: String, domain: String, from plist: URL) async throws(StartupError) {
        let failure = await run(["bootout", "\(domain)/\(label)"])
        if let failure, await isLoaded(label, domain: domain, from: plist) {
            throw .failed(failure)
        }
    }

    func bootstrap(_ plist: URL, domain: String) async throws(StartupError) {
        if let failure = await run(["bootstrap", domain, plist.path(percentEncoded: false)]) {
            throw .failed(failure)
        }
    }

    private func run(_ arguments: [String]) async -> String? {
        do {
            let output = try await runner.run(ToolInvocation(Self.executable, arguments))
            return output.succeeded ? nil : output.lastErrorLine
        } catch {
            return String(describing: error)
        }
    }
}
