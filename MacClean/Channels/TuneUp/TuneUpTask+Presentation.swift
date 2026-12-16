import Foundation
import SystemTools

extension TuneUpTask {
    var title: LocalizedStringResource {
        switch self {
        case .dns: "Flush the DNS cache"
        case .spotlight: "Reindex Spotlight"
        case .openWith: "Rebuild “Open With”"
        case .quickLook: "Rebuild Quick Look previews"
        case .fonts: "Rebuild the font database"
        case .snapshots: "Delete local Time Machine snapshots"
        case .memory: "Free inactive memory"
        case .disk: "Verify the disk"
        }
    }

    var duration: LocalizedStringResource {
        switch self {
        case .dns, .quickLook: "A few seconds"
        case .openWith, .fonts, .memory, .spotlight: "Under a minute"
        case .snapshots, .disk: "A few minutes"
        }
    }

    var note: LocalizedStringResource? {
        switch self {
        case .spotlight: "Search stays incomplete for a while."
        case .snapshots: "Frees purgeable space. Can't be undone. The backup disk is not touched."
        case .fonts: "Refused while a browser is open. Fonts added outside the standard folders may leave the list. Takes effect after you log out."
        case .disk: "Read only."
        case .dns, .openWith, .quickLook, .memory: nil
        }
    }
}

extension PrivacyKind {
    var title: LocalizedStringResource {
        switch self {
        case .history: "History"
        case .cookies: "Cookies"
        case .cache: "Cache"
        }
    }
}
