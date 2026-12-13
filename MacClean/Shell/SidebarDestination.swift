import CleanCore

enum SidebarDestination: Hashable, RawRepresentable {
    case channel(Channel)
    case example

    private static let exampleRawValue = 100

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
