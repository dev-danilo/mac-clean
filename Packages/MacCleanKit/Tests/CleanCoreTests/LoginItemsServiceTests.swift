import Synchronization
import Testing
@testable import CleanCore

private final class ScriptSpy: AppleScriptRunning {
    private let sources = Mutex<[String]>([])
    private let output: String

    init(output: String = "") {
        self.output = output
    }

    var last: String? { sources.withLock { $0.last } }

    func run(_ source: String) async throws(AppleScriptError) -> String {
        sources.withLock { $0.append(source) }
        return output
    }
}

struct LoginItemsServiceTests {
    @Test func readsNamesAndPaths() async throws {
        let spy = ScriptSpy(output: "Zed\t/Applications/Zed.app\nAlfred\t\nBox\tmissing value\n")
        let items = try await LoginItemsService(scriptRunner: spy).items()
        #expect(items == [
            LoginItem(name: "Alfred", path: nil),
            LoginItem(name: "Box", path: nil),
            LoginItem(name: "Zed", path: "/Applications/Zed.app")
        ])
    }

    @Test func quotesTheNameOnRemoval() async throws {
        let spy = ScriptSpy()
        try await LoginItemsService(scriptRunner: spy).remove(LoginItem(name: "A \"B\"", path: nil))
        #expect(spy.last?.hasSuffix(#"delete login item "A \"B\"""#) == true)
    }
}
