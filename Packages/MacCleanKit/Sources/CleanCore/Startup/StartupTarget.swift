import Foundation
import SystemTools

public struct StartupTarget: Hashable, Sendable {
    public let plist: URL
    public let label: String?
    public let folder: StartupFolder
    public let wasLoaded: Bool

    public init(plist: URL, label: String?, folder: StartupFolder, wasLoaded: Bool = false) {
        self.plist = plist
        self.label = label
        self.folder = folder
        self.wasLoaded = wasLoaded
    }

    var isApple: Bool {
        [label, plist.lastPathComponent].compactMap(\.self).contains { $0.lowercased().hasPrefix("com.apple.") }
    }

    var serviceLabel: String? {
        guard let label, !label.isEmpty, !label.contains(where: { $0 == "/" || $0.isNewline || $0 == "\0" }) else { return nil }
        return label
    }
}
