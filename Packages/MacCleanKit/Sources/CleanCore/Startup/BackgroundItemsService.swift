import Darwin
import Foundation

public struct BackgroundItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let developer: String?
    public let isAllowed: Bool
    public let appPath: String?
}

public struct BackgroundItemsService: Sendable {
    private let scriptRunner: any AppleScriptRunning
    private let user: uid_t

    public init() {
        self.init(scriptRunner: OSAScriptRunner(), user: getuid())
    }

    init(scriptRunner: any AppleScriptRunning, user: uid_t) {
        self.scriptRunner = scriptRunner
        self.user = user
    }

    @concurrent
    public func items(prompt: String) async throws(AppleScriptError) -> [BackgroundItem] {
        let output = try await scriptRunner.run("""
        do shell script "/usr/bin/sfltool dumpbtm" with prompt \(AppleScriptLiteral.quote(prompt)) with administrator privileges
        """)
        return Self.parse(output, user: user)
    }

    private static func parse(_ output: String, user: uid_t) -> [BackgroundItem] {
        var records: [[String: String]] = []
        var isOwnUser = false
        for line in output.split(whereSeparator: \.isNewline) {
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.hasPrefix("Records for UID ") {
                isOwnUser = text.hasPrefix("Records for UID \(user) ")
            } else if isOwnUser, text.hasPrefix("#"), text.hasSuffix(":") {
                records.append([:])
            } else if isOwnUser, !records.isEmpty, let colon = text.range(of: ": ") {
                let key = String(text[..<colon.lowerBound])
                records[records.count - 1][key] = String(text[colon.upperBound...])
            }
        }
        let names = Dictionary(
            records.compactMap { record in record["Identifier"].flatMap { id in value(record, "Name").map { (id, $0) } } },
            uniquingKeysWith: { first, _ in first }
        )
        let paths = Dictionary(
            records.compactMap { record in record["Identifier"].flatMap { id in path(record).map { (id, $0) } } },
            uniquingKeysWith: { first, _ in first }
        )
        return records.compactMap { record -> BackgroundItem? in
            guard let identifier = record["Identifier"], let type = record["Type"], isBackground(type) else { return nil }
            let parent = record["Parent Identifier"].flatMap { names[$0] }
            guard let name = parent ?? value(record, "Name") else { return nil }
            let isAllowed = record["Disposition"]?.contains("disallowed") == false
            return BackgroundItem(
                id: identifier,
                name: name,
                developer: value(record, "Developer Name"),
                isAllowed: isAllowed,
                appPath: record["Parent Identifier"].flatMap { paths[$0] } ?? path(record)
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func path(_ record: [String: String]) -> String? {
        guard let text = value(record, "URL") else { return nil }
        if text.hasPrefix("/") { return text }
        guard let url = URL(string: text), url.isFileURL else { return nil }
        return url.path(percentEncoded: false)
    }

    private static func isBackground(_ type: String) -> Bool {
        ["background tasks", "login item", "agent", "daemon"].contains { type.hasPrefix($0 + " (") }
    }

    private static func value(_ record: [String: String], _ key: String) -> String? {
        record[key].flatMap { $0 == "(null)" || $0.isEmpty ? nil : $0 }
    }
}
