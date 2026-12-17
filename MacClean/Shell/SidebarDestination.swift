import CleanCore
import Foundation

enum SidebarDestination: Hashable, RawRepresentable {
    case channel(Channel)
    case example

    private static let exampleRawValue = 100

    static var stored: SidebarDestination {
        let value = UserDefaults.standard.object(forKey: PreferenceKey.selectedChannel) as? Int
        return value.flatMap(SidebarDestination.init(rawValue:)) ?? .channel(.home)
    }

    init?(rawValue: Int) {
        if rawValue == Self.exampleRawValue {
            self = .example
        } else if let channel = Channel(rawValue: rawValue) {
            self = .channel(channel)
        } else {
            return nil
        }
    }

    var rawValue: Int {
        switch self {
        case .channel(let channel): channel.rawValue
        case .example: Self.exampleRawValue
        }
    }
}
