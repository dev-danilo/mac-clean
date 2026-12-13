import SwiftUI

struct AddPathSheet: View {
    let onAdd: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var path = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add a Path")
                .font(.title3.bold())
            TextField("Path", text: $path, prompt: Text(verbatim: "~/Library/Caches/…"))
                .textFieldStyle(.roundedBorder)
                .fontDesign(.monospaced)
            Text("The path is used exactly as typed, with links, “..” and letter case, so the guard can be tested.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add") {
                    onAdd(path)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(path.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}
