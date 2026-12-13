import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FileIcon: View {
    let url: URL

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(for: contentType))
            .resizable()
            .scaledToFit()
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
    }

    private var contentType: UTType {
        if url.hasDirectoryPath {
            return .folder
        }
        return UTType(filenameExtension: url.pathExtension) ?? .data
    }
}
