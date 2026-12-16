import CryptoKit
import Darwin
import Foundation

public struct DuplicateGroup: Identifiable, Sendable {
    public let files: [CandidateFile]
    public let clones: Set<URL>

    public var kept: CandidateFile { files[0] }

    public var id: URL { files[0].url }
}

public struct DuplicateScanner: Sendable {
    public static let minimumBytes: UInt64 = 1_048_576

    private static let headBytes = 65_536
    private static let blockBytes = 1_048_576
    private static let concurrency = 4

    private let collector: CandidateCollector
    private let minimum: UInt64

    public init(
        roots: [URL],
        includesDependencies: Bool = false,
        minimumBytes: UInt64 = Self.minimumBytes,
        isVisible: @escaping @Sendable (URL) -> Bool = { _ in true }
    ) {
        collector = CandidateCollector(roots: roots, includesDependencies: includesDependencies, isVisible: isVisible)
        minimum = minimumBytes
    }

    @concurrent
    public func scan() async throws -> [DuplicateGroup] {
        let floor = minimum
        let files = try await collector.files { _, size in size >= floor }
        let sameSize = Dictionary(grouping: files, by: \.size).values.filter { $0.count > 1 }
        let sameHead = try await Self.split(Array(sameSize), readingAtMost: Self.headBytes)
        let identical = try await Self.split(sameHead, readingAtMost: nil)
        return identical.map(Self.group).sorted {
            ($0.kept.size * UInt64($0.files.count - 1), $1.id.path) > ($1.kept.size * UInt64($1.files.count - 1), $0.id.path)
        }
    }

    private static func split(_ groups: [[CandidateFile]], readingAtMost limit: Int?) async throws -> [[CandidateFile]] {
        var digests: [[SHA256Digest: [CandidateFile]]] = Array(repeating: [:], count: groups.count)
        var queue = groups.enumerated().flatMap { index, files in files.map { (index, $0) } }.makeIterator()
        try await withThrowingTaskGroup(of: (Int, CandidateFile, SHA256Digest?).self) { tasks in
            func addNext() {
                guard let (index, file) = queue.next() else { return }
                tasks.addTask { (index, file, try digest(of: file.url, readingAtMost: limit)) }
            }
            for _ in 0..<concurrency {
                addNext()
            }
            while let (index, file, digest) = try await tasks.next() {
                if let digest {
                    digests[index][digest, default: []].append(file)
                }
                addNext()
            }
        }
        return digests.flatMap { $0.values.filter { $0.count > 1 } }
    }

    private static func digest(of url: URL, readingAtMost limit: Int?) throws -> SHA256Digest? {
        let descriptor = open(url.path(percentEncoded: false), O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }
        _ = fcntl(descriptor, F_NOCACHE, 1)
        var hasher = SHA256()
        var remaining = limit ?? .max
        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: min(blockBytes, remaining), alignment: 16)
        defer { buffer.deallocate() }
        while remaining > 0 {
            try Task.checkCancellation()
            let count = read(descriptor, buffer.baseAddress, min(buffer.count, remaining))
            guard count >= 0 else { return nil }
            if count == 0 { break }
            hasher.update(bufferPointer: UnsafeRawBufferPointer(rebasing: buffer[..<count]))
            remaining -= count
        }
        return hasher.finalize()
    }

    private static func group(_ files: [CandidateFile]) -> DuplicateGroup {
        let ordered = files.sorted {
            ($0.created, $0.modified, $0.url.path.count, $0.url.path) < ($1.created, $1.modified, $1.url.path.count, $1.url.path)
        }
        let identifiers = ordered.map { cloneIdentifier(of: $0.url) }
        let counts = Dictionary(identifiers.compactMap { $0 }.map { ($0, 1) }, uniquingKeysWith: +)
        let clones = zip(ordered, identifiers).filter { $1.map { counts[$0, default: 0] > 1 } ?? false }.map(\.0.url)
        return DuplicateGroup(files: ordered, clones: Set(clones))
    }

    private static func cloneIdentifier(of url: URL) -> UInt64? {
        var request = attrlist()
        request.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        request.forkattr = attrgroup_t(ATTR_CMNEXT_CLONEID)
        var buffer = [UInt8](repeating: 0, count: 12)
        let status = buffer.withUnsafeMutableBytes {
            getattrlist(url.path(percentEncoded: false), &request, $0.baseAddress, $0.count, UInt32(FSOPT_ATTR_CMN_EXTENDED | FSOPT_NOFOLLOW))
        }
        guard status == 0 else { return nil }
        let identifier = buffer.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt64.self) }
        return identifier == 0 ? nil : identifier
    }
}
