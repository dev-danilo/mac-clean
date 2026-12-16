import Foundation
import Scanners

nonisolated struct ScanVolume: Hashable, Identifiable, Sendable {
    let url: URL
    let name: String
    let isHome: Bool

    var id: URL { url }

    static func available() -> [ScanVolume] {
        let home = ScanVolume(url: URL.homeDirectory, name: "Home", isHome: true)
        let external = DiskVolume.mounted(detectingBackups: false)
            .filter { !$0.isStartup && $0.isLocal && !$0.isInternal }
            .map { ScanVolume(url: $0.url, name: $0.name, isHome: false) }
        return [home] + external
    }
}
