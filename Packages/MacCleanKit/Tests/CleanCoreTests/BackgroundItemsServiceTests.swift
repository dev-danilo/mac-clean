import Synchronization
import Testing
@testable import CleanCore

private struct ScriptStub: AppleScriptRunning {
    let output: String

    func run(_ source: String) async throws(AppleScriptError) -> String { output }
}

struct BackgroundItemsServiceTests {
    @Test func keepsOnlyBackgroundItemsOfTheUser() async throws {
        let output = [
            " Records for UID 0 : AAAA",
            " #1:",
            "  Name: Root Thing",
            "  Type: daemon (0x10)",
            "  Identifier: 16.root",
            " Records for UID 501 : BBBB",
            " #1:",
            "  Name: Editor",
            "  Type: app (0x2)",
            "  Disposition: [disabled, allowed, notified] (0xa)",
            "  Identifier: 2.editor",
            "  URL: file:///Applications/My%20Editor.app/",
            " #2:",
            "  Name: Editor - background tasks",
            "  Developer Name: Acme",
            "  Type: background tasks (0x2000)",
            "  Disposition: [enabled, allowed, notified] (0xb)",
            "  Identifier: 8192.editor",
            "  Parent Identifier: 2.editor",
            " #3:",
            "  Name: Helper",
            "  Developer Name: (null)",
            "  Type: login item (0x4)",
            "  Disposition: [enabled, disallowed, notified] (0x9)",
            "  Identifier: 4.helper",
            " #4:",
            "  Name: Old",
            "  Type: legacy agent (0x10008)",
            "  Identifier: 8.old"
        ].joined(separator: "\r")
        let items = try await BackgroundItemsService(scriptRunner: ScriptStub(output: output), user: 501).items(prompt: "p")
        #expect(items == [
            BackgroundItem(id: "8192.editor", name: "Editor", developer: "Acme", isAllowed: true, appPath: "/Applications/My Editor.app/"),
            BackgroundItem(id: "4.helper", name: "Helper", developer: nil, isAllowed: false, appPath: nil)
        ])
    }
}
