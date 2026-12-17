import Foundation
import Observation

@Observable
final class DuplicateScope {
    struct Selection: Equatable, Sendable {
        let roots: [URL]
        let includesDependencies: Bool
    }

    private(set) var addedFolders: [URL]
    var includesDependencies: Bool {
        didSet { UserDefaults.standard.set(includesDependencies, forKey: PreferenceKey.duplicateDependencies) }
    }

    init() {
        addedFolders = (UserDefaults.standard.stringArray(forKey: PreferenceKey.duplicateFolders) ?? [])
            .map { URL(filePath: $0, directoryHint: .isDirectory) }
        includesDependencies = UserDefaults.standard.bool(forKey: PreferenceKey.duplicateDependencies)
    }

    var roots: [URL] {
        ["Downloads", "Documents", "Desktop"].map { URL.homeDirectory.appending(path: $0, directoryHint: .isDirectory) }
            + addedFolders
    }

    var selection: Selection {
        Selection(roots: roots, includesDependencies: includesDependencies)
    }

    func add(_ folder: URL) {
        guard !roots.contains(where: { $0.standardizedFileURL == folder.standardizedFileURL }) else { return }
        addedFolders.append(folder)
        save()
    }

    func remove(_ folder: URL) {
        addedFolders.removeAll { $0 == folder }
        save()
    }

    private func save() {
        UserDefaults.standard.set(addedFolders.map { $0.path(percentEncoded: false) }, forKey: PreferenceKey.duplicateFolders)
    }
}
