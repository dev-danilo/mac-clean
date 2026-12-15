import CleanCore
import Foundation
import Scanners

enum JunkBench {
    static func run(home: URL, clock: ContinuousClock, start: ContinuousClock.Instant) async throws {
        let identifier = "local.macclean"
        let support = URL.applicationSupportDirectory.appending(path: identifier, directoryHint: .isDirectory)
        let policy = RemovalPolicy(
            pathGuard: PathGuard(environment: .current(appBundle: URL(filePath: "/Applications/MacClean.app"), bundleIdentifier: identifier)),
            protectedItems: try ProtectedItemsStore(fileURL: support.appending(path: "protected-items.json"))
        )
        let context = await JunkScanContext.current(
            home: home,
            openApps: await OpenApps.current(),
            xcodeCandidates: [URL(filePath: "/Applications/Xcode.app/Contents/Developer")],
            isVisible: { policy.screen($0) == nil }
        )
        print("contexto: \((clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated)))")
        let scanner = SystemJunkScanner(locations: JunkLocations(home: home), context: context)
        for await result in scanner.results() {
            let elapsed = (clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated))
            let checked = result.items.count { $0.isChecked }
            let size = Double(result.totalSize) / 1_000_000
            print("\(elapsed)\t\(result.category.rawValue)\titens: \(result.items.count)\tmarcados: \(checked)\t\(size.formatted(.number.precision(.fractionLength(1)))) MB")
        }
        print("total: \((clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated)))")
    }
}
