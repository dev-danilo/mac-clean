import Foundation
import Scanners

extension JunkCategory {
    var title: LocalizedStringResource {
        switch self {
        case .appCaches: "App Caches"
        case .logs: "Logs"
        case .xcode: "Xcode"
        case .unavailableSimulators: "Unavailable Simulators"
        case .developerCaches: "Developer Caches"
        case .userCache: "Command-Line Caches (~/.cache)"
        case .aiTools: "AI Tools"
        case .oldAIVersions: "Old AI CLI Versions"
        case .incompleteDownloads: "Incomplete Downloads"
        case .mailAttachments: "Mail Attachments"
        case .iOSUpdates: "iOS Update Files"
        case .deviceBackups: "Device Backups"
        case .installers: "Installers"
        case .buildArtifacts: "Build Artifacts"
        }
    }

    var symbolName: String {
        switch self {
        case .appCaches: "archivebox"
        case .logs: "doc.text"
        case .xcode: "hammer"
        case .unavailableSimulators: "iphone.slash"
        case .developerCaches: "chevron.left.forwardslash.chevron.right"
        case .userCache: "terminal"
        case .aiTools: "brain"
        case .oldAIVersions: "clock.arrow.circlepath"
        case .incompleteDownloads: "arrow.down.circle"
        case .mailAttachments: "paperclip"
        case .iOSUpdates: "iphone"
        case .deviceBackups: "externaldrive"
        case .installers: "shippingbox"
        case .buildArtifacts: "folder.badge.gearshape"
        }
    }
}

extension JunkNotice {
    var explanation: LocalizedStringResource {
        switch self {
        case .needsCommandLineTools:
            "Git worktrees need the Command Line Tools. Install them with “xcode-select --install”."
        }
    }
}

extension WorktreeHold {
    var title: LocalizedStringResource {
        switch self {
        case .uncommittedChanges: "uncommitted changes"
        case .offDefaultBranch: "outside the default branch"
        case .locked: "locked"
        case .inUse: "in use"
        case .recentlyUsed: "used recently"
        case .hasSubmodules: "has submodules"
        case .unverifiable: "couldn't be checked"
        }
    }
}
