import Foundation
import Testing

@Suite("App string catalog")
struct AppCatalogTests {
    private static let catalogURL = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .appending(path: "../../../../MacClean/Resources/Localizable.xcstrings")
        .standardizedFileURL

    private static func strings() throws -> [String: [String: Any]] {
        let data = try Data(contentsOf: catalogURL)
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(root["strings"] as? [String: [String: Any]])
    }

    private static func isTranslated(_ localization: [String: Any]) -> Bool {
        if let unit = localization["stringUnit"] as? [String: Any] {
            return unit["state"] as? String == "translated" && !((unit["value"] as? String) ?? "").isEmpty
        }
        guard let variations = localization["variations"] as? [String: [String: [String: Any]]], !variations.isEmpty else {
            return false
        }
        return variations.values.allSatisfy { cases in cases.values.allSatisfy(isTranslated) }
    }

    @Test("Every phrase has a Brazilian Portuguese translation")
    func everyPhraseIsTranslated() throws {
        let missing = try Self.strings()
            .filter { _, entry in entry["shouldTranslate"] as? Bool != false }
            .filter { _, entry in
                let portuguese = (entry["localizations"] as? [String: [String: Any]])?["pt-BR"]
                return portuguese.map { !Self.isTranslated($0) } ?? true
            }
            .keys
            .sorted()
        #expect(missing.isEmpty, "Missing pt-BR: \(missing)")
    }

    @Test("No phrase is left in the catalog after the code stopped using it")
    func noStalePhrases() throws {
        let stale = try Self.strings()
            .filter { _, entry in entry["extractionState"] as? String == "stale" }
            .keys
            .sorted()
        #expect(stale.isEmpty, "Stale: \(stale)")
    }
}
