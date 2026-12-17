import CleanCore
import Foundation
import Observation
import Scanners
import SystemTools

@Observable
final class PrivacyModel {
    private(set) var items: [PrivacyItem] = []
    var selected: Set<String> = []
    private(set) var outcomes: [String: PrivacyOutcome] = [:]
    private(set) var isScanning = false
    private(set) var hasScanned = false
    private(set) var isCleaning = false
    private(set) var safariIsUnreadable = false
    var asksConfirmation = false
    var showsCompletion = false
    private(set) var cleanedBytes: UInt64 = 0

    var chosenBytes: UInt64 {
        chosen.reduce(0) { $0 &+ $1.size }
    }

    var chosen: [PrivacyItem] {
        items.filter { selected.contains($0.id) }
    }

    var needsHold: Bool {
        chosen.contains { $0.browser == .firefox && $0.kind == .history }
    }

    func scanIfNeeded(services: AppServices) {
        guard !hasScanned else { return }
        scan(services: services)
    }

    func scan(services: AppServices) {
        guard !isScanning, !isCleaning else { return }
        isScanning = true
        outcomes = [:]
        let policy = services.policy
        Task {
            await reload(policy: policy)
            isScanning = false
            hasScanned = true
            ScanLog.record(.tuneUp)
        }
    }

    func release() {
        guard !isScanning, !isCleaning else { return }
        items = []
        selected = []
        outcomes = [:]
        hasScanned = false
    }

    func clean(gesture: DeletionConfirmation.Gesture?, services: AppServices) {
        asksConfirmation = false
        guard !isCleaning, let policy = services.policy else { return }
        let requests = Dictionary(uniqueKeysWithValues: chosen.map { item in
            (PrivacyRequest(browser: item.browser, kind: item.kind, urls: item.urls), item.id)
        })
        let inPlace = requests.keys.filter(\.erasesInPlace).flatMap(\.urls)
        let confirmation = gesture.map { DeletionConfirmation(items: inPlace, gesture: $0) }
        let sizes = Dictionary(uniqueKeysWithValues: chosen.map { ($0.id, $0.size) })
        isCleaning = true
        Task {
            let results = await PrivacyCleaner(policy: policy).clean(
                Array(requests.keys), confirmation: confirmation,
                isOpen: { await Self.isOpen($0) }
            )
            outcomes = Dictionary(uniqueKeysWithValues: results.compactMap { request, outcome in
                requests[request].map { ($0, outcome) }
            })
            selected = []
            await reload(policy: policy)
            isCleaning = false
            let cleaned = outcomes.filter { $0.value == .cleaned }.keys
            guard !cleaned.isEmpty else { return }
            cleanedBytes = cleaned.reduce(0) { $0 &+ (sizes[$1] ?? 0) }
            showsCompletion = true
            SoundEffect.completion.play()
        }
    }

    private func reload(policy: RemovalPolicy?) async {
        let scanner = PrivacyScanner(home: URL.homeDirectory, isVisible: { policy?.screen($0) == nil })
        safariIsUnreadable = scanner.safariIsUnreadable
        items = await scanner.scan()
        selected.formIntersection(items.map(\.id))
    }

    private static func isOpen(_ browser: Browser) -> Bool {
        let apps = OpenApps.current()
        return browser.bundleIdentifiers.contains { apps.app(withBundleIdentifier: $0) != nil }
    }
}
