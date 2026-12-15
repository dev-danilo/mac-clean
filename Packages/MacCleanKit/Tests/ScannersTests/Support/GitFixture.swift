import Foundation
import Testing

struct GitFixture {
    static let git = FileManager.default.isExecutableFile(atPath: "/Library/Developer/CommandLineTools/usr/bin/git")
        ? URL(filePath: "/Library/Developer/CommandLineTools/usr/bin/git")
        : URL(filePath: "/Applications/Xcode.app/Contents/Developer/usr/bin/git")

    static var isAvailable: Bool {
        FileManager.default.isExecutableFile(atPath: git.path(percentEncoded: false))
    }

    let repository: URL

    init(at repository: URL) throws {
        self.repository = repository
        try FileManager.default.createDirectory(at: repository, withIntermediateDirectories: true)
        try run(["init", "--quiet", "-b", "main"])
        try Data("hello\n".utf8).write(to: repository.appending(path: "README.md"))
        try run(["add", "README.md"])
        try run(["commit", "--quiet", "-m", "first"])
    }

    @discardableResult
    func run(_ arguments: [String], in folder: URL? = nil) throws -> String {
        let process = Process()
        process.executableURL = Self.git
        process.arguments = ["-C", (folder ?? repository).path(percentEncoded: false)] + arguments
        process.environment = [
            "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com", "HOME": repository.path(percentEncoded: false)
        ]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else {
            throw GitFixtureError.failed(arguments.joined(separator: " ") + ": " + text)
        }
        return text
    }

    @discardableResult
    func addWorktree(named name: String) throws -> URL {
        let folder = repository.appending(path: ".claude/worktrees/\(name)", directoryHint: .isDirectory)
        try run(["worktree", "add", "--quiet", "-b", name, folder.path(percentEncoded: false)])
        return folder
    }

    func commit(in worktree: URL, file: String) throws {
        try Data("change\n".utf8).write(to: worktree.appending(path: file))
        try run(["add", file], in: worktree)
        try run(["commit", "--quiet", "-m", "change"], in: worktree)
    }
}

enum GitFixtureError: Error {
    case failed(String)
}
