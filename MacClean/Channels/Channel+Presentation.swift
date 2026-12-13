import CleanCore
import SwiftUI

extension Channel {
    var title: LocalizedStringResource {
        switch self {
        case .home: "Home"
        case .systemJunk: "System Junk"
        case .spaceLens: "Space Lens"
        case .largeAndOld: "Large & Old Files"
        case .uninstaller: "Uninstaller"
        case .leftovers: "App Leftovers"
        case .trash: "Trash"
        case .appUpdater: "App Updater"
        case .duplicates: "Duplicates"
        case .loginItems: "Login Items"
        case .tuneUp: "Mac Tune-Up"
        case .disks: "Disks"
        }
    }

    var symbolName: String {
        switch self {
        case .home: "house"
        case .systemJunk: "sparkles"
        case .spaceLens: "chart.pie"
        case .largeAndOld: "doc.badge.clock"
        case .uninstaller: "xmark.app"
        case .leftovers: "shippingbox"
        case .trash: "trash"
        case .appUpdater: "arrow.down.app"
        case .duplicates: "doc.on.doc"
        case .loginItems: "power"
        case .tuneUp: "wrench.and.screwdriver"
        case .disks: "externaldrive"
        }
    }

    var keyEquivalent: KeyEquivalent {
        KeyEquivalent(Character(String(shortcut.digit)))
    }

    var keyModifiers: EventModifiers {
        shortcut.requiresOption ? [.command, .option] : .command
    }
}
