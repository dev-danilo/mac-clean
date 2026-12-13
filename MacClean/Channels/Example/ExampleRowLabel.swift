import AppKit
import SwiftUI

struct ExampleRowLabel: View {
    let item: ExampleItem

    var body: some View {
        switch item {
        case .group(let group):
            Label(group.title, systemImage: group.symbolName)
        case .item(let url):
            Label {
                Text(verbatim: url.lastPathComponent)
            } icon: {
                FileIcon(url: url)
            }
        case .added(let url):
            Label {
                Text(verbatim: url.path(percentEncoded: false))
            } icon: {
                FileIcon(url: url)
            }
        }
    }
}
