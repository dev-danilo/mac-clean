import SwiftUI

struct AccentColorPicker: View {
    @Binding var selection: AccentChoice

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AccentChoice.allCases) { choice in
                Button {
                    selection = choice
                } label: {
                    swatch(for: choice)
                }
                .buttonStyle(.plain)
                .help(Text(choice.title))
                .accessibilityLabel(Text(choice.title))
                .accessibilityAddTraits(choice == selection ? .isSelected : [])
            }
        }
    }

    private func swatch(for choice: AccentChoice) -> some View {
        Circle()
            .fill(choice.color.map(AnyShapeStyle.init) ?? AnyShapeStyle(AngularGradient(colors: Self.multicolor, center: .center)))
            .frame(width: 16, height: 16)
            .overlay {
                Circle()
                    .fill(.white)
                    .frame(width: 6, height: 6)
                    .opacity(choice == selection ? 1 : 0)
            }
            .overlay {
                Circle().strokeBorder(.primary.opacity(0.2))
            }
    }

    private static let multicolor: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink, .red]
}
