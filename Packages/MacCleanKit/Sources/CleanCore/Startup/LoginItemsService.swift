import Foundation

public struct LoginItem: Identifiable, Equatable, Sendable {
    public let name: String
    public let path: String?

    public var id: String { name + "\t" + (path ?? "") }
}

public struct LoginItemsService: Sendable {
    private let scriptRunner: any AppleScriptRunning

    public init() {
        self.init(scriptRunner: OSAScriptRunner())
    }

    init(scriptRunner: any AppleScriptRunning) {
        self.scriptRunner = scriptRunner
    }

    @concurrent
    public func items() async throws(AppleScriptError) -> [LoginItem] {
        let output = try await scriptRunner.run("""
        set itemReport to ""
        tell application "System Events"
        repeat with loginItem in login items
        set itemPath to ""
        try
        set itemPath to path of loginItem
        end try
        set itemReport to itemReport & (name of loginItem) & tab & itemPath & linefeed
        end repeat
        end tell
        return itemReport
        """)
        return Self.parse(output)
    }

    @concurrent
    public func remove(_ item: LoginItem) async throws(AppleScriptError) {
        _ = try await scriptRunner.run("""
        tell application "System Events" to delete login item \(AppleScriptLiteral.quote(item.name))
        """)
    }

    private static func parse(_ output: String) -> [LoginItem] {
        output.split(whereSeparator: \.isNewline)
            .compactMap { line -> LoginItem? in
                let fields = line.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
                guard let name = fields.first, !name.isEmpty else { return nil }
                let path = fields.count > 1 && !fields[1].isEmpty && fields[1] != "missing value" ? String(fields[1]) : nil
                return LoginItem(name: String(name), path: path)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
