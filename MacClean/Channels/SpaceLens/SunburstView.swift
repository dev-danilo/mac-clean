import Scanners
import SwiftUI

struct SunburstView: View {
    let layout: SunburstLayout
    let centerBytes: UInt64
    let open: ([String]) -> Void
    let goUp: () -> Void

    @State private var hovered: SunburstLayout.Arc?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                SunburstRings(layout: layout)
                Canvas { context, size in
                    guard let hovered else { return }
                    context.fill(SunburstRings.path(for: hovered, ringCount: layout.rings.count, in: size), with: .color(.primary.opacity(0.25)))
                }
                VStack {
                    if let hovered {
                        Text(verbatim: hovered.name ?? String(localized: "Other"))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(bytes: hovered.size)
                            .font(.title2.bold())
                    } else {
                        Text(bytes: centerBytes)
                            .font(.title2.bold())
                    }
                }
                .monospacedDigit()
                .frame(width: min(size.width, size.height) * SunburstLayout.holeShare * 0.9)
            }
            .contentShape(.rect)
            .onContinuousHover { phase in
                let arc = switch phase {
                case .active(let point): arc(at: point, in: size)
                case .ended: SunburstLayout.Arc?.none
                }
                if arc != hovered {
                    hovered = arc
                }
            }
            .onTapGesture { point in
                if let arc = arc(at: point, in: size) {
                    if arc.isDirectory {
                        open(arc.trail)
                    }
                } else if hypot(point.x - size.width / 2, point.y - size.height / 2) < min(size.width, size.height) / 2 * SunburstLayout.holeShare {
                    goUp()
                }
            }
        }
        .onChange(of: layout.rings) { hovered = nil }
        .accessibilityHidden(true)
    }

    private func arc(at point: CGPoint, in size: CGSize) -> SunburstLayout.Arc? {
        layout.arc(x: point.x - size.width / 2, y: point.y - size.height / 2, radius: min(size.width, size.height) / 2)
    }
}

struct SunburstRings: View {
    let layout: SunburstLayout

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Canvas { context, size in
            for (ring, arcs) in layout.rings.enumerated() {
                for arc in arcs {
                    let path = Self.path(for: arc, ringCount: layout.rings.count, in: size)
                    let color = arc.isOther ? Color.secondary.opacity(0.4) : Self.color(branch: arc.branch, ring: contrast == .increased ? 0 : ring)
                    context.fill(path, with: .color(color))
                    context.stroke(path, with: .color(Color(nsColor: .windowBackgroundColor)), lineWidth: 1)
                }
            }
        }
    }

    static func color(branch: Int, ring: Int) -> Color {
        let shade = [1.0, 0.7, 0.85, 0.55, 0.95, 0.62][branch % 6]
        return Color.accentColor.opacity(shade * (1 - Double(ring) * 0.15))
    }

    static func path(for arc: SunburstLayout.Arc, ringCount: Int, in size: CGSize) -> Path {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2
        let thickness = radius * (1 - SunburstLayout.holeShare) / Double(ringCount)
        let inner = radius * SunburstLayout.holeShare + thickness * Double(arc.ring)
        let start = Angle.degrees(arc.start * 360 - 90)
        let end = Angle.degrees(arc.end * 360 - 90)
        var path = Path()
        path.addArc(center: center, radius: inner + thickness, startAngle: start, endAngle: end, clockwise: false)
        path.addArc(center: center, radius: inner, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}
