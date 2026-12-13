import AppKit
import Foundation
import SwiftUI
import Testing

@MainActor
@Suite("Language switch without restart")
struct LanguageSwitchTests {
    private let portuguese = Locale(identifier: "pt-BR")
    private let english = Locale(identifier: "en")
    private let englishInBrazil = Locale(identifier: "en_BR")
    private let home = LocalizedStringResource("Home", bundle: .atURL(Bundle.module.bundleURL))

    private func localized(in locale: Locale) -> String {
        var resource = home
        resource.locale = locale
        return String(localized: resource)
    }

    private func pixels(_ view: some View) throws -> Data {
        let renderer = ImageRenderer(content: view.font(.body).fixedSize().padding(4))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let data = try #require(image.dataProvider?.data)
        return data as Data
    }

    @Test("String(localized:) follows the locale it is given")
    func foundationLookup() {
        #expect(localized(in: portuguese) == "Início")
        #expect(localized(in: english) == "Home")
        #expect(localized(in: englishInBrazil) == "Home")
    }

    @Test("A Text with a resource follows the locale of the environment")
    func resourceText() throws {
        for locale in [portuguese, english, englishInBrazil] {
            let switched = try pixels(Text(home).environment(\.locale, locale))
            #expect(switched == (try pixels(Text(verbatim: localized(in: locale)))), "\(locale.identifier)")
        }
        #expect(try pixels(Text(home).environment(\.locale, portuguese)) != (try pixels(Text(home).environment(\.locale, english))))
    }

    @Test("A Text with a key follows the locale of the environment")
    func keyText() throws {
        let switched = try pixels(Text("Home", bundle: .module).environment(\.locale, portuguese))
        #expect(switched == (try pixels(Text(verbatim: localized(in: portuguese)))))
    }

    @Test("A Label and a Button follow the locale of the environment")
    func controls() throws {
        let label = try pixels(Label(home, systemImage: "house").environment(\.locale, portuguese))
        #expect(label == (try pixels(Label(localized(in: portuguese), systemImage: "house"))))
        let button = try pixels(Button(home) {}.environment(\.locale, portuguese))
        #expect(button == (try pixels(Button(localized(in: portuguese)) {})))
    }
}
