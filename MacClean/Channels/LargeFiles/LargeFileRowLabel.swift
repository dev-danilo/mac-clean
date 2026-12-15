import Scanners
import SwiftUI

struct LargeFileRowLabel: View {
    let file: LargeFile

    var body: some View {
        Label {
            HStack(spacing: 8) {
                VStack(alignment: .leading) {
                    Text(verbatim: file.name)
                    Text(verbatim: file.folder.abbreviatingWithTilde)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                Spacer(minLength: 8)
                Text(file.lastUsed, format: .relative(presentation: .named))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            FileIcon(url: file.url)
        }
    }
}

private extension URL {
    var abbreviatingWithTilde: String {
        (path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
    }
}
