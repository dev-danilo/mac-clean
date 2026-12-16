import Darwin
import Foundation

public enum VolumeIdentity {
    public static func of(_ root: URL) -> String? {
        var info = stat()
        guard lstat(root.path(percentEncoded: false), &info) == 0 else { return nil }
        let uuid = (try? URL(filePath: root.path(percentEncoded: false)).resourceValues(forKeys: [.volumeUUIDStringKey]))?.volumeUUIDString
        return "\(uuid ?? "")#\(info.st_dev)"
    }
}
