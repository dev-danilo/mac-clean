import AppKit
import SwiftUI

enum DockIcon {
    private static let pixelSize = 1024
    private static var appliedAccent: AccentChoice?

    static func apply(_ accent: AccentChoice) {
        guard accent != appliedAccent else { return }
        appliedAccent = accent
        guard let color = accent.color else {
            NSApp.applicationIconImage = nil
            return
        }
        let icon = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        NSApp.applicationIconImage = tinted(icon, with: NSColor(color)) ?? icon
    }

    private static func tinted(_ icon: NSImage, with color: NSColor) -> NSImage? {
        var rect = CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
        guard
            let source = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil),
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: pixelSize, height: pixelSize, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }
        context.draw(source, in: rect)
        context.setBlendMode(.color)
        context.setFillColor(color.cgColor)
        context.fill(rect)
        context.setBlendMode(.destinationIn)
        context.draw(source, in: rect)
        guard let image = context.makeImage() else { return nil }
        return NSImage(cgImage: image, size: icon.size)
    }
}
