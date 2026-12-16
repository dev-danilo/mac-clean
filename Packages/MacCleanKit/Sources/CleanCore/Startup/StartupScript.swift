import Foundation
import SystemTools

struct StartupScript: Sendable {
    let locations: StartupLocations
    var launchctl = LaunchControl.executable.path(percentEncoded: false)

    func unload(_ label: String, folder: StartupFolder) -> String {
        let service = ShellQuote.quote("\(locations.domain(folder))/\(label)")
        return "{ \(launchctl) bootout \(service) || ! \(launchctl) print \(service) >/dev/null 2>&1; }"
    }

    func unloading(_ label: String, source: URL, folder: StartupFolder, then command: String) -> String {
        let reload = "\(launchctl) bootstrap \(ShellQuote.quote(locations.domain(folder))) \(ShellQuote.quote(source.plainPath))"
        return "\(unload(label, folder: folder)) && { ( \(command) ) || { \(reload); false; }; }"
    }

    func park(source: URL, label: String?, folder: StartupFolder, wasLoaded: Bool) -> String {
        let parking = locations.parkingFolder(folder, wasLoaded: wasLoaded)
        let name = ShellQuote.quote("./" + source.lastPathComponent)
        let target = ShellQuote.quote(parking.appending(path: source.lastPathComponent).plainPath)
        let unloading = wasLoaded ? label.map { unload($0, folder: folder) } : nil
        let reload = wasLoaded ? "\(launchctl) bootstrap \(ShellQuote.quote(locations.domain(folder))) \(ShellQuote.quote(source.plainPath)); " : ""
        let move = "{ /bin/mv -n -- \(name) \(target) && [ ! -e \(name) ] || { \(reload)false; }; }"
        return [
            prepare(parking),
            pin(source.deletingLastPathComponent()),
            "[ -f \(name) ]", "[ ! -L \(name) ]", "[ ! -e \(target) ]",
            unloading,
            move
        ].compactMap(\.self).joined(separator: " && ")
    }

    func restore(parked: URL, folder: StartupFolder, wasLoaded: Bool) -> String {
        let name = ShellQuote.quote("./" + parked.lastPathComponent)
        let destination = locations.folder(folder).appending(path: parked.lastPathComponent)
        let target = ShellQuote.quote(destination.plainPath)
        let loading = wasLoaded ? "{ \(launchctl) bootstrap \(ShellQuote.quote(locations.domain(folder))) \(target) || { /bin/mv -n -- \(target) \(name); false; }; }" : nil
        return [
            verify(parked.deletingLastPathComponent()),
            pin(parked.deletingLastPathComponent()),
            "[ -f \(name) ]", "[ ! -L \(name) ]", "[ ! -e \(target) ]", "[ ! -L \(target) ]",
            "/bin/mv -n -- \(name) \(target)",
            "[ ! -e \(name) ]",
            loading
        ].compactMap(\.self).joined(separator: " && ")
    }

    private func pin(_ folder: URL) -> String {
        let path = ShellQuote.quote(folder.plainPath)
        return "cd -P -- \(path) && [ \"$(/bin/pwd -P)\" = \(path) ]"
    }

    private func levels(_ parking: URL) -> [URL] {
        let state = parking.deletingLastPathComponent()
        let storage = state.deletingLastPathComponent()
        let owner = storage.deletingLastPathComponent()
        return [owner.deletingLastPathComponent(), owner, storage, state, parking]
    }

    private func prepare(_ parking: URL) -> String {
        "( umask 022 && /bin/mkdir -p -- \(ShellQuote.quote(parking.plainPath)) ) && \(verify(parking))"
    }

    private func verify(_ parking: URL) -> String {
        let expected = ShellQuote.quote("\(locations.systemOwner) 755")
        return levels(parking).map { level in
            let path = ShellQuote.quote(level.plainPath)
            return "[ ! -L \(path) ] && [ \"$(/usr/bin/stat -f '%u %Lp' \(path))\" = \(expected) ]"
        }.joined(separator: " && ")
    }
}
