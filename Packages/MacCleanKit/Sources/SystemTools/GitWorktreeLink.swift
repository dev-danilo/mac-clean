import Foundation

public struct GitWorktreeLink: Equatable, Sendable {
    private static let riskySections: Set<String> = ["filter", "include", "includeif"]
    private static let riskyCoreKeys: Set<String> = ["fsmonitor", "hookspath", "worktree"]

    public let worktree: URL
    public let gitDirectory: URL
    public let commonDirectory: URL

    public init?(worktree: URL) {
        guard
            let text = try? String(contentsOf: worktree.appending(path: ".git"), encoding: .utf8),
            let line = text.split(whereSeparator: \.isNewline).first, line.hasPrefix("gitdir:")
        else { return nil }
        let path = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
        let gitDirectory = path.hasPrefix("/") ? URL(filePath: path, directoryHint: .isDirectory) : worktree.appending(path: path)
        guard
            let gitDirectory = Self.resolved(gitDirectory),
            let common = try? String(contentsOf: gitDirectory.appending(path: "commondir"), encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines),
            !common.isEmpty,
            let commonDirectory = Self.resolved(common.hasPrefix("/") ? URL(filePath: common) : gitDirectory.appending(path: common)),
            Self.resolved(gitDirectory.deletingLastPathComponent()) == Self.resolved(commonDirectory.appending(path: "worktrees")),
            let back = try? String(contentsOf: gitDirectory.appending(path: "gitdir"), encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines),
            let resolvedWorktree = Self.resolved(worktree),
            Self.resolved(URL(filePath: back)) == Self.resolved(resolvedWorktree.appending(path: ".git"))
        else { return nil }
        self.worktree = resolvedWorktree
        self.gitDirectory = gitDirectory
        self.commonDirectory = commonDirectory
    }

    public var hasRiskyConfiguration: Bool {
        [commonDirectory.appending(path: "config"), commonDirectory.appending(path: "config.worktree"), gitDirectory.appending(path: "config.worktree")]
            .contains(where: Self.isRisky)
    }

    static func isRisky(_ config: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: config.path(percentEncoded: false)) else { return false }
        guard let text = try? String(contentsOf: config, encoding: .utf8) else { return true }
        var section = ""
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces).lowercased()
            if line.hasPrefix("[") {
                section = String(line.dropFirst().prefix { $0.isLetter })
                if riskySections.contains(section) {
                    return true
                }
            } else if section == "core", let key = line.split(separator: "=").first?.trimmingCharacters(in: .whitespaces),
                      riskyCoreKeys.contains(key) {
                return true
            }
        }
        return false
    }

    private static func resolved(_ url: URL) -> URL? {
        guard let real = realpath(url.path(percentEncoded: false), nil) else { return nil }
        defer { free(real) }
        return URL(filePath: String(cString: real))
    }
}
