import Foundation

struct CleanupReport: Codable {
    let date: Date
    let paths: [String]
    let bytes: UInt64

    private static var file: URL {
        AppServices.supportFolder.appending(path: "auto-cleanup.json")
    }

    static func latest() -> CleanupReport? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(CleanupReport.self, from: $0) }
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? FileManager.default.createDirectory(at: AppServices.supportFolder, withIntermediateDirectories: true)
        try? data.write(to: Self.file, options: .atomic)
    }
}
