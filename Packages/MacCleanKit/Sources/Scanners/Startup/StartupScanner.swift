import Darwin
import Foundation
import SystemTools

public struct StartupScanner: Sendable {
    private let locations: StartupLocations
    private let isVisible: @Sendable (URL) -> Bool

    public init(locations: StartupLocations, isVisible: @escaping @Sendable (URL) -> Bool = { _ in true }) {
        self.locations = locations
        self.isVisible = isVisible
    }

    public func scan(installed: [InstalledApp]) -> [StartupEntry] {
        StartupFolder.allCases.flatMap { folder in
            let active = plists(in: locations.folder(folder))
                .filter(isVisible)
                .compactMap { entry(at: $0, folder: folder, isEnabled: true, wasLoaded: false, installed: installed) }
            let parked = [true, false].flatMap { wasLoaded in
                plists(in: locations.parkingFolder(folder, wasLoaded: wasLoaded))
                    .filter { isVisible(locations.folder(folder).appending(path: $0.lastPathComponent)) }
                    .compactMap { entry(at: $0, folder: folder, isEnabled: false, wasLoaded: wasLoaded, installed: installed) }
            }
            return active + parked
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func plists(in folder: URL) -> [URL] {
        FolderListing.items(in: folder)
            .filter { !$0.isDirectory && !$0.isSymbolicLink && $0.fileExtension == "plist" }
            .map(\.url)
    }

    private func entry(at url: URL, folder: StartupFolder, isEnabled: Bool, wasLoaded: Bool, installed: [InstalledApp]) -> StartupEntry? {
        let values = (try? Data(contentsOf: url))
            .flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: Any]
        let label = values?["Label"] as? String
        let identifier = label ?? url.deletingPathExtension().lastPathComponent
        guard !AppleIdentifier.matches(identifier) else { return nil }
        let program = Self.program(in: values)
        return StartupEntry(
            plist: url,
            label: label,
            folder: folder,
            isEnabled: isEnabled,
            wasLoaded: wasLoaded,
            program: program,
            ownerName: Self.owner(of: identifier, values: values, program: program, installed: installed),
            isOrphan: program.map(Self.isMissing) ?? false
        )
    }

    private static func program(in values: [String: Any]?) -> URL? {
        let path = values?["Program"] as? String ?? (values?["ProgramArguments"] as? [String])?.first
        guard let path, path.hasPrefix("/") else { return nil }
        return URL(filePath: path)
    }

    private static func owner(of identifier: String, values: [String: Any]?, program: URL?, installed: [InstalledApp]) -> String? {
        if let program {
            let components = program.pathComponents
            if let index = components.firstIndex(where: { $0.hasSuffix(".app") }) {
                return String(components[index].dropLast(4))
            }
        }
        let associated = values?["AssociatedBundleIdentifiers"]
        let identifiers = (associated as? [String]) ?? (associated as? String).map { [$0] } ?? []
        let key = identifier.lowercased()
        return installed.first { app in
            guard let bundle = app.bundleIdentifier?.lowercased() else { return false }
            return identifiers.contains { $0.lowercased() == bundle } || key == bundle || key.hasPrefix(bundle + ".")
        }?.name
    }

    private static func isMissing(_ program: URL) -> Bool {
        let path = program.path(percentEncoded: false)
        guard !path.hasPrefix("/Volumes/") else { return false }
        var information = stat()
        return stat(path, &information) != 0 && errno == ENOENT
    }
}
