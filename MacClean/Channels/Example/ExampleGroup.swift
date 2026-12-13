import Foundation

nonisolated enum ExampleGroup: String, CaseIterable, Sendable {
    case caches
    case logs
    case downloads
    case added

    var title: LocalizedStringResource {
        switch self {
        case .caches: "Caches"
        case .logs: "Logs"
        case .downloads: "Downloads"
        case .added: "Added by hand"
        }
    }

    var symbolName: String {
        switch self {
        case .caches: "archivebox"
        case .logs: "doc.text"
        case .downloads: "arrow.down.circle"
        case .added: "hand.point.up.left"
        }
    }
}
