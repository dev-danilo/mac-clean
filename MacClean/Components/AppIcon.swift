import AppKit
import SwiftUI

struct AppIcon: View {
    let url: URL
    var size: CGFloat = 16

    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2)
                    .resizable()
            } else {
                Image(systemName: "app")
                    .resizable()
                    .foregroundStyle(.tertiary)
            }
        }
        .scaledToFit()
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: url) {
            image = await AppIconCache.shared.image(for: url, points: size)
        }
    }
}

actor AppIconCache {
    static let shared = AppIconCache()

    private var images: [String: CGImage] = [:]
    private var order: [String] = []
    private let limit = 200

    func image(for url: URL, points: CGFloat) async -> CGImage? {
        let key = "\(url.path(percentEncoded: false))#\(Int(points))"
        if let cached = images[key] {
            return cached
        }
        guard let image = await Self.render(url, pixels: Int(points * 2)) else { return nil }
        images[key] = image
        order.append(key)
        if order.count > limit {
            images[order.removeFirst()] = nil
        }
        return image
    }

    @concurrent
    private nonisolated static func render(_ url: URL, pixels: Int) async -> CGImage? {
        let icon = NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false))
        var rect = CGRect(x: 0, y: 0, width: pixels, height: pixels)
        return icon.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}
