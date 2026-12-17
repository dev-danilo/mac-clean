import SwiftUI

enum OnboardingStep: Int, CaseIterable {
    case welcome
    case scanning
    case trash
    case protection
    case diskAccess
    case menuBar

    var symbolName: String {
        switch self {
        case .welcome: "bubbles.and.sparkles"
        case .scanning: "magnifyingglass"
        case .trash: "trash"
        case .protection: "lock.shield"
        case .diskAccess: "externaldrive.badge.checkmark"
        case .menuBar: "menubar.rectangle"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .welcome: "Welcome to MacClean"
        case .scanning: "Scanning only reads"
        case .trash: "The Trash is the default"
        case .protection: "Some things are never touched"
        case .diskAccess: "Full Disk Access"
        case .menuBar: "In the menu bar"
        }
    }

    var message: LocalizedStringKey {
        switch self {
        case .welcome: "Find junk, large files and leftovers, and decide what goes."
        case .scanning: "Nothing is moved or deleted until you press the action button."
        case .trash: "Cleanups go to the Trash. Deleting for good always asks you to hold the button."
        case .protection: "A fixed guard covers system and personal folders. Press P to protect any other item."
        case .diskAccess: "Optional. Without it, macOS hides part of the Library and scans find less."
        case .menuBar: "MacClean can stay in the menu bar with system readings. Scheduled scans are off until you turn them on in Settings."
        }
    }
}
