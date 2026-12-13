import CleanCore
import SwiftUI

struct CheckableRow<Label: View>: View {
    let state: CheckState
    let isLocked: Bool
    let size: UInt64
    let setChecked: (Bool) -> Void
    @ContentBuilder let label: Label

    var body: some View {
        HStack {
            CheckBox(state: state, isLocked: isLocked, setChecked: setChecked)
            label
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
                .opacity(isLocked ? 1 : 0)
                .accessibilityLabel(Text("Locked"))
                .accessibilityHidden(!isLocked)
            Text(bytes: size)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
