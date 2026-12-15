import Scanners
import SwiftUI

struct JunkItemLabel: View {
    let item: JunkItem

    @Environment(\.locale) private var locale

    var body: some View {
        Label {
            HStack(spacing: 6) {
                name
                if let note {
                    Text(note)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            FileIcon(url: item.url)
        }
    }

    @ViewBuilder
    private var name: some View {
        switch item.detail {
        case .simulator(let name, let runtime):
            Text(verbatim: "\(name) · \(runtime)")
        case .deviceBackup(let deviceName?, _):
            Text("Backup of \(deviceName)")
        default:
            Text(verbatim: item.url.lastPathComponent)
        }
    }

    private var note: LocalizedStringResource? {
        if !item.holds.isEmpty {
            let reasons = item.holds.map { $0.title.resolved(in: locale) }.formatted(.list(type: .and).locale(locale))
            return "Kept: \(reasons)"
        }
        switch item.detail {
        case .ownerIsOpen(let name): return "“\(name)” is open"
        case .versionInUse: return "Running now"
        case .recentlyModified: return "Still downloading?"
        case .installer(let appName): return "\(appName) is already installed"
        case .deviceBackup(_, let date?): return "Backed up on \(date, format: .dateTime.day().month().year())"
        case .idleProject(let name, let days): return "\(name), idle for \(days) days"
        case .worktree(let repository, let branch?): return "Repository \(repository), branch \(branch)"
        case .worktree(let repository, nil): return "Repository \(repository)"
        case .deviceBackup, .simulator, nil: return nil
        }
    }
}
