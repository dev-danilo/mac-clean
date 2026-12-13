import SwiftUI

extension AppLanguage {
    var title: Text {
        switch self {
        case .system: Text("System Language")
        case .portuguese: Text(verbatim: "Português (Brasil)")
        case .english: Text(verbatim: "English")
        }
    }
}
