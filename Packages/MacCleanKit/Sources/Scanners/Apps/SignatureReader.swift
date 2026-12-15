import Foundation

struct SignatureReader: Sendable {
    static let system = SignatureReader { CodeSignature.details(of: $0) }

    let details: @Sendable (URL) -> CodeSignature.Details?

    func team(of url: URL) -> String? {
        details(url)?.team
    }
}
