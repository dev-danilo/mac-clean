import Foundation

public enum PermissionKind: String, CaseIterable, Sendable {
    case fullDiskAccess
    case finderAutomation
    case notifications
    case loginItem
}

public enum PermissionState: String, Sendable {
    case granted
    case denied
    case notAsked
    case unknown
}

public struct DiagnosticsReport: Sendable {
    public struct Entry: Sendable {
        public let channel: Channel
        public let lastScan: Date?
        public let freedBytes: UInt64

        public init(channel: Channel, lastScan: Date?, freedBytes: UInt64) {
            self.channel = channel
            self.lastScan = lastScan
            self.freedBytes = freedBytes
        }
    }

    private let appVersion: String
    private let systemVersion: OperatingSystemVersion
    private let permissions: [PermissionKind: PermissionState]
    private let entries: [Entry]

    public init(
        appVersion: String,
        systemVersion: OperatingSystemVersion,
        permissions: [PermissionKind: PermissionState],
        entries: [Entry]
    ) {
        self.appVersion = appVersion
        self.systemVersion = systemVersion
        self.permissions = permissions
        self.entries = entries
    }

    public var text: String {
        let system = "\(systemVersion.majorVersion).\(systemVersion.minorVersion).\(systemVersion.patchVersion)"
        var lines = ["MacClean \(appVersion)", "macOS \(system)", "", "Permissions"]
        lines += PermissionKind.allCases.map { "\($0.rawValue): \((permissions[$0] ?? .unknown).rawValue)" }
        lines += ["", "Channels"]
        lines += entries.map { entry in
            let scan = entry.lastScan.map { $0.formatted(.iso8601) } ?? "never"
            return "\(entry.channel): last scan \(scan), freed \(entry.freedBytes) bytes"
        }
        return lines.joined(separator: "\n")
    }
}
