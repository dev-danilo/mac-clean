import Foundation
import Scanners

nonisolated enum LeftoverRow: Sendable {
    case orphanGroup(name: String, bundleIdentifier: String)
    case installedApp(InstalledApp)
    case location(LibraryLocation)
    case leftover(Leftover)
}
