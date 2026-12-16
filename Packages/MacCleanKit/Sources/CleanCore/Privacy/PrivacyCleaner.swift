import Foundation
import SystemTools

public struct PrivacyRequest: Hashable, Sendable {
    public let browser: Browser
    public let kind: PrivacyKind
    public let urls: [URL]

    public init(browser: Browser, kind: PrivacyKind, urls: [URL]) {
        self.browser = browser
        self.kind = kind
        self.urls = urls
    }

    public var erasesInPlace: Bool {
        browser == .firefox && kind == .history
    }
}

public enum PrivacyOutcome: Equatable, Sendable {
    case cleaned
    case browserOpen
    case needsConfirmation
    case failed(String)
}

public struct PrivacyCleaner: Sendable {
    private static let protectedNames: Set<String> = [
        "bookmarks", "bookmarks.bak", "bookmarks.plist", "login data", "login data for account", "logins.json", "key4.db"
    ]

    private let policy: RemovalPolicy
    private let remover: any FileRemoving

    public init(policy: RemovalPolicy) {
        self.init(policy: policy, remover: SystemFileRemover())
    }

    init(policy: RemovalPolicy, remover: any FileRemoving) {
        self.policy = policy
        self.remover = remover
    }

    @concurrent
    public func clean(
        _ requests: [PrivacyRequest],
        confirmation: DeletionConfirmation?,
        isOpen: @Sendable (Browser) async -> Bool
    ) async -> [PrivacyRequest: PrivacyOutcome] {
        let inPlace = requests.filter(\.erasesInPlace).flatMap(\.urls)
        let confirmed = inPlace.isEmpty || (confirmation.map { (try? $0.redeem(for: inPlace)) != nil } ?? false)
        var outcomes: [PrivacyRequest: PrivacyOutcome] = [:]
        for request in requests {
            if await isOpen(request.browser) {
                outcomes[request] = .browserOpen
            } else if request.erasesInPlace && !confirmed {
                outcomes[request] = .needsConfirmation
            } else {
                outcomes[request] = clean(request)
            }
        }
        return outcomes
    }

    private func clean(_ request: PrivacyRequest) -> PrivacyOutcome {
        for url in request.urls {
            guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { continue }
            guard let location = allowed(url) else { return .failed(url.lastPathComponent) }
            do {
                if request.erasesInPlace && url.lastPathComponent == PrivacyPaths.firefoxHistory {
                    try FirefoxHistory.erase(at: location)
                } else {
                    try remover.moveToTrash(location)
                }
            } catch let failure as FirefoxHistory.Failure {
                return .failed(failure.message)
            } catch {
                return .failed(error.localizedDescription)
            }
        }
        return .cleaned
    }

    private func allowed(_ url: URL) -> URL? {
        guard !Self.protectedNames.contains(url.lastPathComponent.lowercased()) else { return nil }
        guard case .allowed(let location) = policy.verdict(for: url) else { return nil }
        return location
    }
}
