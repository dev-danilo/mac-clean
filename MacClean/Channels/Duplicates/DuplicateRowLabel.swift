import Scanners
import SwiftUI

struct DuplicateRowLabel: View {
    let row: DuplicateRow

    var body: some View {
        switch row {
        case .group(let name, let count):
            HStack {
                Text(verbatim: name).font(.headline)
                Text("\(count) copies")
                    .foregroundStyle(.secondary)
            }
        case .copy(let file, let isKept, let isClone):
            HStack {
                FileIcon(url: file.url)
                VStack(alignment: .leading) {
                    Text(verbatim: file.url.lastPathComponent)
                    Text(verbatim: file.url.deletingLastPathComponent().path(percentEncoded: false))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    if isClone {
                        Text("Clone: removing it frees almost no space.")
                            .font(.callout)
                            .foregroundStyle(.orange)
                    }
                }
                if isKept {
                    Text("Stays")
                        .font(.callout.bold())
                        .foregroundStyle(.green)
                }
            }
        case .photo(let photo, _):
            Text(verbatim: photo.file.url.lastPathComponent)
        }
    }
}
