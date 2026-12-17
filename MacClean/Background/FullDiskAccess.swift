import Foundation

enum FullDiskAccess {
    static var isMissing: Bool {
        let protected = URL.homeDirectory.appending(path: "Library/Safari", directoryHint: .isDirectory)
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: protected.path(percentEncoded: false))
            return false
        } catch CocoaError.fileReadNoPermission {
            return true
        } catch {
            return false
        }
    }
}
