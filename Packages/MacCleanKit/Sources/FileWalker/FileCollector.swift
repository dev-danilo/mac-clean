import Foundation

struct FileCollector {
    private var files: [FoundFile] = []
    private var packages: [FoundFile] = []
    private var packageSizes: [UInt64] = []

    mutating func add(path: String, attributes: EntryAttributes) {
        files.append(FoundFile(url: URL(filePath: path), attributes: attributes, isPackage: false))
    }

    mutating func startPackage(at path: String, attributes: EntryAttributes, size: UInt64) -> Int {
        packages.append(FoundFile(url: URL(filePath: path, directoryHint: .isDirectory), attributes: attributes, isPackage: true))
        packageSizes.append(size)
        return packages.count - 1
    }

    mutating func add(_ size: UInt64, toPackage package: Int) {
        packageSizes[package] &+= size
    }

    consuming func finish(matching predicate: (EntryAttributes) -> Bool) -> [FoundFile] {
        for (package, size) in zip(packages, packageSizes) {
            let attributes = package.attributes.replacingAllocatedSize(with: size)
            if predicate(attributes) {
                files.append(FoundFile(url: package.url, attributes: attributes, isPackage: true))
            }
        }
        return files
    }
}
