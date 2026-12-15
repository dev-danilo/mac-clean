public struct ToolOutput: Equatable, Sendable {
    public let status: Int32
    public let standardOutput: String
    public let standardError: String

    public init(status: Int32, standardOutput: String, standardError: String) {
        self.status = status
        self.standardOutput = standardOutput
        self.standardError = standardError
    }

    public var succeeded: Bool {
        status == 0
    }

    public var lastErrorLine: String {
        standardError.split(whereSeparator: \.isNewline).last.map(String.init) ?? ""
    }
}
