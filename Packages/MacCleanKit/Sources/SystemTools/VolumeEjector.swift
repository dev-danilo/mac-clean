import Darwin
import Foundation

public struct VolumeBlocker: Hashable, Identifiable, Sendable {
    public let processIdentifier: pid_t
    public let name: String

    public var id: pid_t { processIdentifier }

    public init(processIdentifier: pid_t, name: String) {
        self.processIdentifier = processIdentifier
        self.name = name
    }
}

public enum EjectOutcome: Equatable, Sendable {
    case ejected
    case busy([VolumeBlocker])
    case failed(String)
}

public struct VolumeEjector: Sendable {
    public init() {}

    @concurrent
    public func eject(_ volume: URL) async -> EjectOutcome {
        do {
            try await FileManager.default.unmountVolume(at: volume, options: [.allPartitionsAndEjectDisk, .withoutUI])
            return .ejected
        } catch {
            let dissenter = (error as NSError).userInfo[NSFileManagerUnmountDissentingProcessIdentifierErrorKey] as? NSNumber
            var found = blockers(of: volume)
            if found.isEmpty, let pid = dissenter?.int32Value, pid > 0, pid != getpid() {
                found = [blocker(pid)]
            }
            return found.isEmpty ? .failed(error.localizedDescription) : .busy(found)
        }
    }

    public func blockers(of volume: URL) -> [VolumeBlocker] {
        let path = volume.path(percentEncoded: false)
        let flags = UInt32(PROC_LISTPIDSPATH_PATH_IS_VOLUME | PROC_LISTPIDSPATH_EXCLUDE_EVTONLY)
        let needed = proc_listpidspath(UInt32(PROC_ALL_PIDS), 0, path, flags, nil, 0)
        guard needed > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(needed) / MemoryLayout<pid_t>.size + 16)
        let written = pids.withUnsafeMutableBytes { buffer in
            proc_listpidspath(UInt32(PROC_ALL_PIDS), 0, path, flags, buffer.baseAddress, Int32(buffer.count))
        }
        guard written > 0 else { return [] }
        let own = getpid()
        return Set(pids.prefix(Int(written) / MemoryLayout<pid_t>.size))
            .filter { $0 > 0 && $0 != own }
            .sorted()
            .map(blocker)
    }

    private func blocker(_ pid: pid_t) -> VolumeBlocker {
        var buffer = [CChar](repeating: 0, count: 2 * Int(MAXCOMLEN) + 1)
        let length = proc_name(pid, &buffer, UInt32(buffer.count))
        let name = String(decoding: buffer.prefix(max(0, Int(length))).map(UInt8.init(bitPattern:)), as: UTF8.self)
        return VolumeBlocker(processIdentifier: pid, name: name.isEmpty ? "\(pid)" : name)
    }
}
