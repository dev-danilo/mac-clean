import Foundation

public enum PrivilegedCommand: Hashable, Sendable {
    case moveToTrash(URL)
}
