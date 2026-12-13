struct DirectoryListing: Sendable {
    var names: [UInt8] = []
    var entries: [RawEntry] = []
    var unreadableEntries = 0
    var wasInterrupted = false

    func nameBytes(of entry: RawEntry) -> ArraySlice<UInt8> {
        names[entry.nameStart..<(entry.nameStart + entry.nameLength)]
    }

    func path(of entry: RawEntry, in directory: String) -> String {
        let name = String(decoding: nameBytes(of: entry), as: UTF8.self)
        return directory.hasSuffix("/") ? directory + name : directory + "/" + name
    }
}
