import Foundation
import SystemTools

public struct DiskVolume: Hashable, Identifiable, Sendable {
    public enum Access: Sendable {
        case startup
        case timeMachine
        case network
        case readOnly
        case cleanable
    }

    public let url: URL
    public let name: String
    public let format: String
    public let totalBytes: UInt64
    public let availableBytes: UInt64
    public let identity: String?
    public let isStartup: Bool
    public let isInternal: Bool
    public let isLocal: Bool
    public let isReadOnly: Bool
    public let isEjectable: Bool
    public let isTimeMachine: Bool

    public init(
        url: URL,
        name: String,
        format: String = "",
        totalBytes: UInt64 = 0,
        availableBytes: UInt64 = 0,
        identity: String? = nil,
        isStartup: Bool = false,
        isInternal: Bool = false,
        isLocal: Bool = true,
        isReadOnly: Bool = false,
        isEjectable: Bool = false,
        isTimeMachine: Bool = false
    ) {
        self.url = url
        self.name = name
        self.format = format
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.identity = identity
        self.isStartup = isStartup
        self.isInternal = isInternal
        self.isLocal = isLocal
        self.isReadOnly = isReadOnly
        self.isEjectable = isEjectable
        self.isTimeMachine = isTimeMachine
    }

    public var id: URL { url }

    public var access: Access {
        if isStartup { return .startup }
        if isTimeMachine { return .timeMachine }
        if !isLocal { return .network }
        if isReadOnly { return .readOnly }
        return .cleanable
    }

    public var canEject: Bool {
        access == .cleanable && (isEjectable || !isInternal)
    }

    @concurrent
    public static func current() async -> [DiskVolume] {
        mounted()
    }

    public static func mounted(detectingBackups: Bool = true) -> [DiskVolume] {
        let keys: [URLResourceKey] = [
            .volumeLocalizedNameKey, .volumeLocalizedFormatDescriptionKey, .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
            .volumeIsRootFileSystemKey, .volumeIsInternalKey, .volumeIsLocalKey, .volumeIsReadOnlyKey, .volumeIsEjectableKey
        ]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { url -> DiskVolume? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            let isStartup = values.volumeIsRootFileSystem ?? false
            let isLocal = values.volumeIsLocal ?? false
            let important = values.volumeAvailableCapacityForImportantUsage ?? 0
            let available = important > 0 ? important : Int64(values.volumeAvailableCapacity ?? 0)
            return DiskVolume(
                url: url,
                name: values.volumeLocalizedName ?? url.lastPathComponent,
                format: values.volumeLocalizedFormatDescription ?? "",
                totalBytes: UInt64(max(0, values.volumeTotalCapacity ?? 0)),
                availableBytes: UInt64(max(0, available)),
                identity: isStartup ? nil : VolumeIdentity.of(url),
                isStartup: isStartup,
                isInternal: values.volumeIsInternal ?? false,
                isLocal: isLocal,
                isReadOnly: values.volumeIsReadOnly ?? true,
                isEjectable: values.volumeIsEjectable ?? false,
                isTimeMachine: detectingBackups && !isStartup && isLocal && TimeMachineVolume.isBackup(root: url)
            )
        }
    }
}
