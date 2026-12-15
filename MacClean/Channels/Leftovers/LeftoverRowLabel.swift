import Scanners
import SwiftUI

struct LeftoverRowLabel: View {
    let row: LeftoverRow

    var body: some View {
        switch row {
        case .orphanGroup(let name, let bundleIdentifier):
            Label {
                HStack(spacing: 6) {
                    Text(verbatim: name)
                    Text(verbatim: bundleIdentifier)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "app.dashed")
            }
        case .installedApp(let app):
            Label {
                HStack(spacing: 6) {
                    Text(verbatim: app.url.lastPathComponent)
                    if let version = app.version {
                        Text("Version \(version)")
                            .foregroundStyle(.secondary)
                    }
                }
            } icon: {
                AppIcon(url: app.url)
            }
        case .location(let location):
            Label(location.title, systemImage: location.symbolName)
        case .leftover(let leftover):
            Label {
                HStack(spacing: 6) {
                    Text(verbatim: leftover.url.lastPathComponent)
                    if leftover.isShared {
                        Text("Shared by apps of the same developer")
                            .foregroundStyle(.orange)
                    } else if leftover.location.needsAdministrator {
                        Text("Needs your password")
                            .foregroundStyle(.secondary)
                    } else if !leftover.isExactMatch {
                        Text("Found by name only")
                            .foregroundStyle(.secondary)
                    }
                }
            } icon: {
                FileIcon(url: leftover.url)
            }
        }
    }
}
