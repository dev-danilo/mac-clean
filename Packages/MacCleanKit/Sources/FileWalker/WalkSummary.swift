public struct WalkSummary: Equatable, Sendable {
    public internal(set) var items = 0
    public internal(set) var allocatedBytes: UInt64 = 0
    public internal(set) var directories = 0
    public internal(set) var inaccessibleDirectories = 0
    public internal(set) var unreadableEntries = 0
    public internal(set) var skippedMountPoints = 0
    public internal(set) var duplicateHardLinks = 0

    init() {}

    init(singleItemOf allocatedSize: UInt64) {
        items = 1
        allocatedBytes = allocatedSize
    }

    func progress(isFinal: Bool) -> WalkProgress {
        WalkProgress(items: items, allocatedBytes: allocatedBytes, directories: directories, isFinal: isFinal)
    }
}
