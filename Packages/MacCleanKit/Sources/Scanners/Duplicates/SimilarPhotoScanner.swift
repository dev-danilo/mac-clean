import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

public struct SimilarPhoto: Sendable {
    public let file: CandidateFile
    public let pixels: Int
}

public struct SimilarGroup: Identifiable, Sendable {
    public let photos: [SimilarPhoto]

    public var kept: SimilarPhoto { photos[0] }

    public var id: URL { photos[0].file.url }
}

public struct SimilarPhotoScanner: Sendable {
    public static let minimumBytes: UInt64 = 102_400

    private static let thumbnailPixels = 360
    private static let concurrency = 3

    private let collector: CandidateCollector
    private let minimum: UInt64
    private let threshold: Double

    public init(
        roots: [URL],
        minimumBytes: UInt64 = Self.minimumBytes,
        threshold: Double = 0.3,
        isVisible: @escaping @Sendable (URL) -> Bool = { _ in true }
    ) {
        collector = CandidateCollector(roots: roots, includesDependencies: false, isVisible: isVisible)
        minimum = minimumBytes
        self.threshold = threshold
    }

    @concurrent
    public func scan() async throws -> [SimilarGroup] {
        let floor = minimum
        let files = try await collector.files { url, size in
            size >= floor && UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true
        }
        let prints = try await Self.prints(of: files)
        var groups: [(print: FeaturePrintObservation, photos: [SimilarPhoto])] = []
        for (photo, print) in prints.sorted(by: { Self.isBetter($0.0, than: $1.0) }) {
            try Task.checkCancellation()
            let closest = groups.indices
                .map { ($0, (try? print.distance(to: groups[$0].print)) ?? .infinity) }
                .min { $0.1 < $1.1 }
            if let (index, distance) = closest, distance <= threshold {
                groups[index].photos.append(photo)
            } else {
                groups.append((print, [photo]))
            }
        }
        return groups.filter { $0.photos.count > 1 }.map { SimilarGroup(photos: $0.photos) }
    }

    private static func isBetter(_ first: SimilarPhoto, than second: SimilarPhoto) -> Bool {
        (first.pixels, first.file.size, second.file.url.path) > (second.pixels, second.file.size, first.file.url.path)
    }

    private static func prints(of files: [CandidateFile]) async throws -> [(SimilarPhoto, FeaturePrintObservation)] {
        var results: [(SimilarPhoto, FeaturePrintObservation)] = []
        var queue = files.makeIterator()
        try await withThrowingTaskGroup(of: (SimilarPhoto, FeaturePrintObservation)?.self) { tasks in
            func addNext() {
                guard let file = queue.next() else { return }
                tasks.addTask { await print(of: file) }
            }
            for _ in 0..<concurrency {
                addNext()
            }
            while let result = try await tasks.next() {
                try Task.checkCancellation()
                if let result {
                    results.append(result)
                }
                addNext()
            }
        }
        return results
    }

    private static func print(of file: CandidateFile) async -> (SimilarPhoto, FeaturePrintObservation)? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(file.url as CFURL, options),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: thumbnailPixels
              ] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, options) as? [CFString: Any],
              let observation = try? await GenerateImageFeaturePrintRequest().perform(on: thumbnail)
        else { return nil }
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        return (SimilarPhoto(file: file, pixels: width * height), observation)
    }
}
