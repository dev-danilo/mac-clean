import Foundation

public struct FetchedData: Sendable {
    let data: Data?
    let etag: String?

    public init(data: Data?, etag: String? = nil) {
        self.data = data
        self.etag = etag
    }
}

public protocol UpdateFetching: Sendable {
    func fetch(_ url: URL, etag: String?) async throws -> FetchedData
}

public struct HTTPSFetcher: UpdateFetching {
    private static let maximumSize = 64 << 20

    private let session: URLSession

    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 120
        session = URLSession(configuration: configuration)
    }

    public func fetch(_ url: URL, etag: String?) async throws -> FetchedData {
        guard url.scheme?.lowercased() == "https" else { throw URLError(.unsupportedURL) }
        var request = URLRequest(url: url)
        request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, response.url?.scheme?.lowercased() == "https" else {
            throw URLError(.badServerResponse)
        }
        if response.statusCode == 304 {
            return FetchedData(data: nil, etag: etag)
        }
        guard response.statusCode == 200, data.count <= Self.maximumSize else { throw URLError(.badServerResponse) }
        return FetchedData(data: data, etag: response.value(forHTTPHeaderField: "ETag"))
    }
}
