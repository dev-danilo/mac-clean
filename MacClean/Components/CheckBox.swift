import CleanCore
import SwiftUI

struct CheckBox: View {
    let state: CheckState
    let isLocked: Bool
    let setChecked: (Bool) -> Void

    var body: some View {
        Toggle(sources: sources, isOn: \.self) {
            EmptyView()
        }
        .toggleStyle(.checkbox)
        .labelsHidden()
        .disabled(isLocked)
    }

    private var sources: [Binding<Bool>] {
        switch state {
        case .checked: [source(true)]
        case .unchecked: [source(false)]
        case .mixed: [source(true), source(false)]
        }
    }

    private func source(_ value: Bool) -> Binding<Bool> {
        Binding { value } set: { setChecked($0) }
    }
}
