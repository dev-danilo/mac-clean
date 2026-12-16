import Foundation

public enum TimeMachineVolume {
    private static let suffixes = [".backup", ".previous", ".inprogress"]

    public static func isBackup(root: URL) -> Bool {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path(percentEncoded: false))) ?? []
        return names.contains { name in
            let folded = name.lowercased()
            return folded == "backups.backupdb" || suffixes.contains { folded.hasSuffix($0) }
        }
    }
}
