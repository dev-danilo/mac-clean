import Foundation

struct LibraryIndex {
    let entries: [LibraryEntry]

    init(home: URL, systemLibrary: URL, locations: [LibraryLocation] = LibraryLocation.allCases) {
        entries = locations.flatMap { location in
            location.folders(home: home, systemLibrary: systemLibrary).flatMap { folder in
                FolderListing.items(in: folder)
                    .filter { $0.name != ".DS_Store" && ($0.isSymbolicLink ? location.isLaunchPlist : true) }
                    .filter { location != .preferences || $0.nameKey != "byhost" }
                    .map { Self.entry(for: $0, in: location) }
            }
        }
    }

    private static func entry(for item: ListedItem, in location: LibraryLocation) -> LibraryEntry {
        let display = identifier(from: item.name, in: location)
        return LibraryEntry(
            url: item.url,
            location: location,
            identifier: display?.lowercased(),
            displayIdentifier: display,
            nameKey: item.nameKey,
            bundleIdentifier: location.isBundle && !item.isSymbolicLink ? BundleInfo(bundle: item.url)?.bundleIdentifier?.lowercased() : nil,
            program: location.isLaunchPlist && !item.isSymbolicLink ? program(in: item.url) : nil
        )
    }

    static func identifier(from name: String, in location: LibraryLocation) -> String? {
        var text = name
        for suffix in [".plist", ".savedState", ".binarycookies"] where text.lowercased().hasSuffix(suffix.lowercased()) {
            text.removeLast(suffix.count)
        }
        if location == .preferencesByHost, let last = text.split(separator: ".").last, isHostIdentifier(last) {
            text.removeLast(last.count + 1)
        }
        if location == .groupContainers, let first = text.split(separator: ".").first, isTeamIdentifier(first) {
            text.removeFirst(first.count + 1)
        }
        for prefix in ["group.", "groups.", "systemgroup."] where text.lowercased().hasPrefix(prefix) {
            text.removeFirst(prefix.count)
        }
        return isReverseDomain(text, minimumComponents: 2) ? text : nil
    }

    static func team(of entry: LibraryEntry) -> String? {
        guard entry.location == .groupContainers, let first = entry.url.lastPathComponent.split(separator: ".").first,
              isTeamIdentifier(first) else { return nil }
        return String(first)
    }

    static func isReverseDomain(_ text: String, minimumComponents: Int) -> Bool {
        let components = text.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count >= minimumComponents, let first = components.first, first.allSatisfy(\.isLetter) else { return false }
        return components.allSatisfy { component in
            !component.isEmpty && component.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
        }
    }

    private static func isTeamIdentifier(_ text: Substring) -> Bool {
        text.count == 10 && text.allSatisfy { $0.isASCII && ($0.isUppercase || $0.isNumber) }
    }

    private static func isHostIdentifier(_ text: Substring) -> Bool {
        (text.count == 36 || text.count == 12) && text.allSatisfy { $0.isHexDigit || $0 == "-" }
    }

    private static func program(in plist: URL) -> String? {
        guard let values = BundleInfo.propertyList(at: plist) else { return nil }
        let program = values["Program"] as? String ?? (values["ProgramArguments"] as? [String])?.first
        return program?.lowercased()
    }
}
