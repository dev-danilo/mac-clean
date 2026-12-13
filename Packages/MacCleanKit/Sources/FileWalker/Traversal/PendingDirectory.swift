struct PendingDirectory<Token: Sendable>: Sendable {
    let path: String
    let token: Token
}
