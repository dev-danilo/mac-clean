import CleanCore
import ImageIO
import Scanners
import SwiftUI

struct PhotoTile: View {
    let photo: SimilarPhoto
    let isKept: Bool
    let state: CheckState
    let setChecked: (Bool) -> Void

    @State private var thumbnail: CGImage?

    var body: some View {
        VStack(alignment: .leading) {
            Group {
                if let thumbnail {
                    Image(decorative: thumbnail, scale: 2)
                        .resizable()
                        .scaledToFit()
                } else {
                    Color.secondary.opacity(0.1)
                }
            }
            .frame(width: 160, height: 120)
            HStack {
                CheckBox(state: state, isLocked: isKept, setChecked: setChecked)
                Text(verbatim: photo.file.url.lastPathComponent)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            HStack {
                Text(bytes: photo.file.allocatedSize)
                if isKept {
                    Text("Stays").bold().foregroundStyle(.green)
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
        .frame(width: 160)
        .accessibilityElement(children: .combine)
        .help(photo.file.url.path(percentEncoded: false))
        .task(id: photo.file.url) {
            thumbnail = await Self.load(photo.file.url)
        }
    }

    @concurrent
    private nonisolated static func load(_ url: URL) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320
        ] as CFDictionary)
    }
}
