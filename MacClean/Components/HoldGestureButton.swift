import CleanCore
import SwiftUI

struct HoldGestureButton: View {
    let title: LocalizedStringResource
    let onConfirm: (DeletionConfirmation.Gesture) -> Void
    let onAccessibilityPress: () -> Void

    @State private var hold = HoldToConfirm()
    @State private var fill = 0.0
    @State private var showsHint = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack {
            Text(title)
                .bold()
                .foregroundStyle(.white)
                .padding(.vertical, 8)
                .frame(minWidth: 220)
                .background {
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.red.opacity(0.5))
                        Rectangle().fill(.red).scaleEffect(x: fill, anchor: .leading)
                    }
                    .clipShape(.capsule)
                }
                .contentShape(.capsule)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in press() }
                        .onEnded { _ in release() }
                )
                .focusable()
                .focused($isFocused)
                .onAppear { isFocused = true }
                .onKeyPress(keys: [.space, .return], phases: [.down, .repeat, .up]) { key in
                    key.phase == .up ? release() : press()
                    return .handled
                }
                .onKeyPress(.escape) {
                    guard hold.isHolding else { return .ignored }
                    cancel()
                    return .handled
                }
                .accessibilityElement()
                .accessibilityLabel(Text(title))
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(Text("Hold for one and a half seconds to confirm."))
                .accessibilityAction { onAccessibilityPress() }
            Text("Hold the button until the bar fills up.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .opacity(showsHint ? 1 : 0)
                .accessibilityHidden(!showsHint)
        }
        .task(id: hold.pressedAt) {
            await completeWhenHeld()
        }
        .task(id: showsHint) {
            guard showsHint else { return }
            try? await Task.sleep(for: .seconds(3))
            showsHint = false
        }
    }

    private func press() {
        guard !hold.isHolding, !hold.isConfirmed else { return }
        hold.press(at: .now)
        showsHint = false
        withAnimation(.linear(duration: HoldToConfirm.requiredHold / .seconds(1))) {
            fill = 1
        }
    }

    private func release() {
        switch hold.release(at: .now) {
        case .confirmed(let gesture):
            onConfirm(gesture)
        case .tooShort:
            empty()
            showsHint = true
        case .ignored:
            break
        }
    }

    private func cancel() {
        hold.cancel()
        empty()
    }

    private func empty() {
        withAnimation(.easeOut(duration: 0.2)) {
            fill = 0
        }
    }

    private func completeWhenHeld() async {
        guard let pressedAt = hold.pressedAt else { return }
        try? await Task.sleep(until: pressedAt + HoldToConfirm.requiredHold, clock: .continuous)
        guard !Task.isCancelled, let gesture = hold.complete(at: .now) else { return }
        onConfirm(gesture)
    }
}
