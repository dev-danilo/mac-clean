import Foundation
import SystemTools

extension SystemJunkScanner {
    private static let incompleteExtensions: Set<String> = ["download", "crdownload", "part", "partial", "opdownload"]
    private static let installerExtensions: Set<String> = ["dmg", "pkg", "mpkg", "zip"]
    private static let recentDownload: TimeInterval = 600

    func incompleteDownloads() -> [JunkCandidate] {
        FolderListing.items(in: locations.downloads)
            .filter { !$0.isSymbolicLink && Self.incompleteExtensions.contains($0.fileExtension) }
            .map { item in
                let isRecent = item.modified.map { context.now.timeIntervalSince($0) < Self.recentDownload } ?? false
                return JunkCandidate(url: item.url, isChecked: !isRecent, detail: isRecent ? .recentlyModified : nil)
            }
    }

    func installers() -> [JunkCandidate] {
        let matcher = InstallerMatcher(apps: context.installedApps)
        return FolderListing.items(in: locations.downloads)
            .filter { !$0.isSymbolicLink && Self.installerExtensions.contains($0.fileExtension) }
            .compactMap { item in
                matcher.appName(forInstallerNamed: item.name).map { name in
                    JunkCandidate(url: item.url, isChecked: false, detail: .installer(appName: name))
                }
            }
    }

    func iOSUpdates() -> [JunkCandidate] {
        FolderListing.folders(in: locations.iTunes)
            .filter { $0.nameKey.hasSuffix("software updates") }
            .flatMap { FolderListing.items(in: $0.url) }
            .filter { !$0.isSymbolicLink && $0.fileExtension == "ipsw" }
            .map { JunkCandidate(url: $0.url, isChecked: true) }
    }

    func deviceBackups() -> [JunkCandidate] {
        FolderListing.folders(in: locations.deviceBackups).map { item in
            let info = (try? Data(contentsOf: item.url.appending(path: "Info.plist")))
                .flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] }
            return JunkCandidate(
                url: item.url,
                isChecked: false,
                detail: .deviceBackup(deviceName: info?["Device Name"] as? String, date: info?["Last Backup Date"] as? Date)
            )
        }
    }

    func unavailableSimulators() async -> [JunkCandidate] {
        guard let devices = await SimulatorList.unavailableDevices(using: context.runner, tools: context.tools) else { return [] }
        return devices.compactMap { device in
            let folder = locations.simulatorDevices.appending(path: device.identifier, directoryHint: .isDirectory)
            guard FolderListing.exists(folder) else { return nil }
            var candidate = JunkCandidate(url: folder, isChecked: true, detail: .simulator(name: device.name, runtime: device.runtime))
            candidate.removal = .unavailableSimulator
            return candidate
        }
    }
}
