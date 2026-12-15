import Darwin
import Foundation

public struct ProcessSnapshot: Sendable {
    struct Entry: Sendable {
        let executable: String?
        let workingDirectory: String?
    }

    public static let empty = ProcessSnapshot(entries: [])

    private let entries: [Entry]

    init(entries: [Entry]) {
        self.entries = entries.map { Entry(executable: $0.executable.map(Self.key), workingDirectory: $0.workingDirectory.map(Self.key)) }
    }

    public static func capture() -> ProcessSnapshot {
        let estimate = Int(proc_listallpids(nil, 0))
        guard estimate > 0 else { return .empty }
        var pids = [pid_t](repeating: 0, count: estimate + 64)
        let count = pids.withUnsafeMutableBufferPointer { buffer in
            proc_listallpids(buffer.baseAddress, Int32(buffer.count * MemoryLayout<pid_t>.size))
        }
        return ProcessSnapshot(entries: pids.prefix(max(0, Int(count))).filter { $0 > 0 }.map { pid in
            Entry(executable: executablePath(of: pid), workingDirectory: workingDirectory(of: pid))
        })
    }

    func hasProcess(inside folder: URL) -> Bool {
        let folder = Self.key(Self.resolved(folder))
        return entries.contains { entry in
            [entry.workingDirectory, entry.executable].contains { $0.map { Self.isInside($0, folder) } ?? false }
        }
    }

    func hasExecutable(inside item: URL) -> Bool {
        let item = Self.key(Self.resolved(item))
        return entries.contains { $0.executable.map { Self.isInside($0, item) } ?? false }
    }

    private static func isInside(_ path: String, _ folder: String) -> Bool {
        path == folder || path.hasPrefix(folder + "/")
    }

    private static func key(_ path: String) -> String {
        let dataVolume = "/System/Volumes/Data"
        let mapped = path.hasPrefix(dataVolume + "/") ? String(path.dropFirst(dataVolume.count)) : path
        return mapped.precomposedStringWithCanonicalMapping.lowercased()
    }

    private static func resolved(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        guard let real = realpath(path, nil) else { return path }
        defer { free(real) }
        return String(cString: real)
    }

    private static func executablePath(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)).map(UInt8.init(bitPattern:)), as: UTF8.self)
    }

    private static func workingDirectory(of pid: pid_t) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let path = withUnsafeBytes(of: &info.pvi_cdir.vip_path) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        return path.isEmpty ? nil : path
    }
}
