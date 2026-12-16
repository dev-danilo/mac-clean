import Darwin
import Foundation

public struct CandidateFile: Hashable, Sendable {
    public let url: URL
    public let size: UInt64
    public let allocatedSize: UInt64
    public let created: Date
    public let modified: Date
    let device: Int32
    let inode: UInt64
    let modifiedNanoseconds: Int

    init?(url: URL) {
        var info = stat()
        guard lstat(url.path(percentEncoded: false), &info) == 0,
              info.st_mode & S_IFMT == S_IFREG,
              info.st_flags & UInt32(SF_DATALESS) == 0
        else { return nil }
        self.url = url
        size = UInt64(max(0, info.st_size))
        allocatedSize = UInt64(max(0, info.st_blocks)) * 512
        created = Date(timeIntervalSince1970: TimeInterval(info.st_birthtimespec.tv_sec))
        modified = Date(timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec))
        device = info.st_dev
        inode = info.st_ino
        modifiedNanoseconds = info.st_mtimespec.tv_sec * 1_000_000_000 + info.st_mtimespec.tv_nsec
    }

    public var isUnchanged: Bool {
        CandidateFile(url: url).map {
            $0.device == device && $0.inode == inode && $0.size == size && $0.modifiedNanoseconds == modifiedNanoseconds
        } ?? false
    }
}
