import Foundation

protocol UpdateDownloading: Sendable {
    func download(_ url: URL, to destination: URL) async throws
}

struct HTTPSDownloader: UpdateDownloading {
    private static let maximumSize = 8 << 30

    func download(_ url: URL, to destination: URL) async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 1800
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (temporary, response) = try await session.download(from: url)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200,
              response.url?.scheme?.lowercased() == "https"
        else { throw URLError(.badServerResponse) }
        let size = try temporary.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= Self.maximumSize else { throw URLError(.dataLengthExceedsMaximum) }
        try FileManager.default.moveItem(at: temporary, to: destination)
    }
}
