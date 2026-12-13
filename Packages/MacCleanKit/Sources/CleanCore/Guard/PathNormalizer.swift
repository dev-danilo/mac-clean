import Darwin
import Foundation

enum PathNormalizer {
    private static let dataVolume = "/System/Volumes/Data"

    static func normalize(_ url: URL) -> NormalizedItem? {
        guard url.isFileURL else { return nil }
        let raw = url.path(percentEncoded: false)
        guard raw.hasPrefix("/") else { return nil }
        let components = raw.split(separator: "/").map(String.init)
        guard let name = components.last, name != ".", name != ".." else {
            return NormalizedItem(location: NormalizedPath(mapFirmlink(resolve(components))), linkTarget: nil)
        }
        let directory = resolve(components.dropLast())
        let location = append(name, to: directory)
        let target = linkTarget(of: location, in: directory).map { NormalizedPath(mapFirmlink($0)) }
        return NormalizedItem(location: NormalizedPath(mapFirmlink(location)), linkTarget: target)
    }

    private static func resolve<Components: Collection<String>>(_ components: Components) -> String {
        let parts = Array(components)
        for count in stride(from: parts.count, through: 0, by: -1) {
            if let resolved = realPath("/" + parts.prefix(count).joined(separator: "/")) {
                return appendLexically(parts.dropFirst(count), to: resolved)
            }
        }
        return appendLexically(parts, to: "/")
    }

    private static func appendLexically<Components: Collection<String>>(_ components: Components, to base: String) -> String {
        var parts = base.split(separator: "/").map(String.init)
        for component in components {
            switch component {
            case ".":
                continue
            case "..":
                if !parts.isEmpty {
                    parts.removeLast()
                }
            default:
                parts.append(component)
            }
        }
        return "/" + parts.joined(separator: "/")
    }

    private static func append(_ name: String, to directory: String) -> String {
        directory == "/" ? "/" + name : directory + "/" + name
    }

    private static func linkTarget(of path: String, in directory: String) -> String? {
        guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: path) else { return nil }
        let absolute = destination.hasPrefix("/") ? destination : append(destination, to: directory)
        return resolve(absolute.split(separator: "/").map(String.init))
    }

    private static func mapFirmlink(_ path: String) -> String {
        if path == dataVolume {
            return "/"
        }
        if path.hasPrefix(dataVolume + "/") {
            return String(path.dropFirst(dataVolume.count))
        }
        return path
    }

    private static func realPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}
