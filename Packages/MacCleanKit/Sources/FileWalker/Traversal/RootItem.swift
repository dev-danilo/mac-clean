import Darwin

struct RootItem {
    let path: String
    let isDirectory: Bool
    let device: Int32
    let allocatedSize: UInt64

    init(path: String, isDirectory: Bool, device: Int32, allocatedSize: UInt64) {
        self.path = path
        self.isDirectory = isDirectory
        self.device = device
        self.allocatedSize = allocatedSize
    }

    init(path: String) throws(WalkError) {
        var info = stat()
        guard lstat(path, &info) == 0 else { throw WalkError.unreachable(path: path, code: errno) }
        self.init(
            path: path,
            isDirectory: info.st_mode & S_IFMT == S_IFDIR,
            device: info.st_dev,
            allocatedSize: UInt64(clamping: info.st_blocks) * 512
        )
    }

    func directory() throws(WalkError) -> RootItem {
        guard isDirectory else { throw WalkError.notADirectory(path: path) }
        return self
    }
}
