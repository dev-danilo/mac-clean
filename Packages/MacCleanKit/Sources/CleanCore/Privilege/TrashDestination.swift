import Foundation

enum TrashDestination {
    static func unique(for source: URL, in trash: URL, reservedNames: inout Set<String>) -> URL {
        let name = source.lastPathComponent
        let fileExtension = source.pathExtension
        let stem = fileExtension.isEmpty ? name : String(name.dropLast(fileExtension.count + 1))
        var candidate = name
        var counter = 2
        while reservedNames.contains(candidate.lowercased()) || exists(trash.appending(path: candidate)) {
            candidate = fileExtension.isEmpty ? "\(stem) \(counter)" : "\(stem) \(counter).\(fileExtension)"
            counter += 1
        }
        reservedNames.insert(candidate.lowercased())
        return trash.appending(path: candidate)
    }

    private static func exists(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))) != nil
    }
}
