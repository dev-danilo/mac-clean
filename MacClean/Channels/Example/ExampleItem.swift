import Foundation

nonisolated enum ExampleItem: Sendable {
    case group(ExampleGroup)
    case item(URL)
    case added(URL)
}
