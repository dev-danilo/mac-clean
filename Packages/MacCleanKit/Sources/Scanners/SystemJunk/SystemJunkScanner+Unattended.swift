extension SystemJunkScanner {
    public func unattendedItems(openNow: @Sendable () async -> OpenApps) async -> [JunkItem] {
        let measured = await items(from: unattendedCandidates())
        let latest = SystemJunkScanner(locations: locations, context: context.replacing(openApps: await openNow()))
        let stillFree = Set(latest.unattendedCandidates().map(\.url))
        return measured.filter { stillFree.contains($0.url) }
    }

    private func unattendedCandidates() -> [JunkCandidate] {
        let installed = OpenApps(context.installedApps.map {
            RunningApp(bundleIdentifier: $0.bundleIdentifier, name: $0.name, bundleURL: $0.url)
        })
        let owned = appCaches().filter { installed.owner(ofItemNamed: $0.url.lastPathComponent) != nil }
        return (owned + aiAppCaches()).filter { $0.isChecked && $0.detail == nil }
    }
}
