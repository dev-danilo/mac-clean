enum AppleScriptLiteral {
    static func quote(_ text: String) -> String {
        let escaped = text
            .replacing("\\", with: "\\\\")
            .replacing("\"", with: "\\\"")
        return "\"" + escaped + "\""
    }
}
