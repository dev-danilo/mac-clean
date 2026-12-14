import Darwin
import Foundation

enum PathNormalizer {
    private static let dataVolume = "/System/Volumes/Data"

    static func normalize(_ url: URL) -> NormalizedItem? {
        guard url.isFileURL, url.baseURL == nil else { return nil }
        let raw = url.path(percentEncoded: false)
        guard raw.hasPrefix("/") else { return nil }
        let components = NormalizedPath.components(of: raw)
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
        var parts = NormalizedPath.components(of: base)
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
        return resolve(NormalizedPath.components(of: absolute))
    }

    static func storedURL(of location: NormalizedPath) -> URL {
        guard let stored = storedPath(of: location.path).map(mapFirmlink), NormalizedPath(stored).key == location.key else {
            return location.url
        }
        return URL(filePath: stored)
    }

    private static func storedPath(of path: String) -> String? {
        let descriptor = open(path, O_EVTONLY | O_SYMLINK | O_NONBLOCK | O_CLOEXEC)
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(descriptor, F_GETPATH, &buffer) != -1 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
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
