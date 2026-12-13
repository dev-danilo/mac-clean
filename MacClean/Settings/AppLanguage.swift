import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case portuguese = "pt-BR"
    case english = "en"

    private static let launchLanguagesKey = "AppleLanguages"

    var id: Self { self }

    var locale: Locale {
        switch self {
        case .system: .autoupdatingCurrent
        case .portuguese, .english: Locale(identifier: rawValue)
        }
    }

    func applyToNextLaunch() {
        switch self {
        case .system:
            UserDefaults.standard.removeObject(forKey: Self.launchLanguagesKey)
        case .portuguese, .english:
            UserDefaults.standard.set([rawValue], forKey: Self.launchLanguagesKey)
        }
    }
}
