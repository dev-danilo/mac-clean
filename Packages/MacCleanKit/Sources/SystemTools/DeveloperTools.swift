import Foundation

public struct DeveloperTools: Equatable, Sendable {
    public static let standardXcode = URL(filePath: "/Applications/Xcode.app/Contents/Developer", directoryHint: .isDirectory)

    public let git: URL?
    public let simctl: URL?

    public init(git: URL?, simctl: URL?) {
        self.git = git
        self.simctl = simctl
    }

    public var simulatorEnvironment: [String: String] {
        guard let simctl else { return [:] }
        let developer = simctl.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return ["DEVELOPER_DIR": developer.path(percentEncoded: false)]
    }

    public static func locate(
        runner: any ToolRunning = ToolRunner(),
        xcodeCandidates: [URL] = [standardXcode],
        isTrusted: @Sendable (URL) -> Bool = AppleSignature.isApple
    ) async -> DeveloperTools {
        let selected = await selectedDirectory(runner: runner)
        let directories = [selected].compactMap { $0 } + xcodeCandidates
        func tool(_ path: String) -> URL? {
            directories.lazy
                .map { $0.appending(path: path) }
                .first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) && isTrusted($0) }
        }
        return DeveloperTools(git: tool("usr/bin/git"), simctl: tool("usr/bin/simctl"))
    }

    private static func selectedDirectory(runner: any ToolRunning) async -> URL? {
        let invocation = ToolInvocation(URL(filePath: "/usr/bin/xcode-select"), ["-p"], timeout: .seconds(5))
        guard let output = try? await runner.run(invocation), output.succeeded else { return nil }
        let path = output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.hasPrefix("/") ? URL(filePath: path, directoryHint: .isDirectory) : nil
    }
}
