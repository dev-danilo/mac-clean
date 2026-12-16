public enum AppleIdentifier {
    public static func matches(_ identifier: String) -> Bool {
        let key = identifier.lowercased()
        return key == "com.apple" || key.hasPrefix("com.apple.") || key.contains(".com.apple.") || key.hasSuffix(".com.apple")
    }
}
