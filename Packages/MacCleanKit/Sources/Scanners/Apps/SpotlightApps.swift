import Foundation

@MainActor
public enum SpotlightApps {
    public static func onOtherVolumes(timeout: Duration = .seconds(3)) async -> [URL] {
        let keys: [URLResourceKey] = [.volumeIsRootFileSystemKey, .volumeIsLocalKey, .volumeIsReadOnlyKey]
        let volumes = (FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? [])
            .filter { volume in
                let values = try? volume.resourceValues(forKeys: Set(keys))
                return values?.volumeIsRootFileSystem == false && values?.volumeIsLocal == true && values?.volumeIsReadOnly == false
            }
        guard !volumes.isEmpty else { return [] }
        let paths = await withCheckedContinuation { (continuation: CheckedContinuation<[String], Never>) in
            SpotlightGatherer(volumes: volumes, continuation: continuation).start(timeout: timeout)
        }
        return paths.filter { !$0.contains(".app/") }.map { URL(filePath: $0, directoryHint: .isDirectory) }
    }
}

@MainActor
private final class SpotlightGatherer {
    private let query = NSMetadataQuery()
    private let continuation: CheckedContinuation<[String], Never>
    private var observer: (any NSObjectProtocol)?
    private var timeout: Task<Void, Never>?
    private var isFinished = false

    init(volumes: [URL], continuation: CheckedContinuation<[String], Never>) {
        self.continuation = continuation
        query.predicate = NSPredicate(format: "kMDItemContentType == 'com.apple.application-bundle'")
        query.searchScopes = volumes
    }

    func start(timeout: Duration) {
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish() }
        }
        guard query.start() else {
            finish()
            return
        }
        self.timeout = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            self?.finish()
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        timeout?.cancel()
        query.stop()
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        let paths = (0..<query.resultCount).compactMap { index in
            (query.result(at: index) as? NSMetadataItem)?.value(forAttribute: NSMetadataItemPathKey) as? String
        }
        continuation.resume(returning: paths)
    }
}
