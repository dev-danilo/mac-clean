import Foundation

public enum PrivilegedCommand: Hashable, Sendable {
    case flushDNSCache
    case reindexSpotlight
    case deleteLocalSnapshots
    case purgeInactiveMemory
    case moveToTrash(URL)

    var fixedShellCommand: String? {
        switch self {
        case .flushDNSCache:
            "/usr/bin/dscacheutil -flushcache && /usr/bin/killall -HUP mDNSResponder"
        case .reindexSpotlight:
            "/usr/bin/mdutil -E /"
        case .deleteLocalSnapshots:
            "/usr/bin/tmutil deletelocalsnapshots /"
        case .purgeInactiveMemory:
            "/usr/sbin/purge"
        case .moveToTrash:
            nil
        }
    }
}
