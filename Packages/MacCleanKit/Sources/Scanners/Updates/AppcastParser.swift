import Foundation
import SystemTools

struct AppcastParser {
    struct Item {
        var version: String?
        var shortVersion: String?
        var minimumSystem: String?
        var channel: String?
        var notes: String?
        var link: String?
        var enclosure: [String: String] = [:]
    }

    static func latest(in data: Data, publicKey: String?, system: String) -> Release? {
        let delegate = Delegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        var best: Release?
        for item in delegate.items {
            guard let release = release(of: item, publicKey: publicKey, system: system) else { continue }
            if best.map({ VersionNumber.isNewer(release.build ?? release.version, than: $0.build ?? $0.version) }) ?? true {
                best = release
            }
        }
        return best
    }

    private static func release(of item: Item, publicKey: String?, system: String) -> Release? {
        guard item.channel == nil, item.enclosure["sparkle:os"].map({ $0 == "macos" }) ?? true else { return nil }
        if let minimum = item.minimumSystem, VersionNumber.isNewer(minimum, than: system) {
            return nil
        }
        let build = item.enclosure["sparkle:version"] ?? item.version
        guard let version = item.enclosure["sparkle:shortVersionString"] ?? item.shortVersion ?? build else { return nil }
        var package: UpdatePackage?
        if let url = URL.web(item.enclosure["url"]), UpdatePackage.isInstallable(url) {
            if let publicKey {
                package = item.enclosure["sparkle:edSignature"].map {
                    UpdatePackage(url: url, checksum: .edSignature(signature: $0, publicKey: publicKey))
                }
            } else {
                package = UpdatePackage(url: url)
            }
        }
        return Release(version: version, build: build, package: package, notes: URL.web(item.notes), page: URL.web(item.link))
    }

    private final class Delegate: NSObject, XMLParserDelegate {
        var items: [Item] = []
        private var item: Item?
        private var text = ""
        private var deltaDepth = 0

        func parser(
            _ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?,
            attributes: [String: String]
        ) {
            text = ""
            switch element {
            case "item": item = Item()
            case "sparkle:deltas": deltaDepth += 1
            case "enclosure" where deltaDepth == 0: item?.enclosure = attributes
            default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            text = ""
            switch element {
            case "item":
                if let item {
                    items.append(item)
                }
                item = nil
            case "sparkle:deltas": deltaDepth -= 1
            case "sparkle:version": item?.version = value
            case "sparkle:shortVersionString": item?.shortVersion = value
            case "sparkle:minimumSystemVersion": item?.minimumSystem = value
            case "sparkle:channel": item?.channel = value
            case "sparkle:releaseNotesLink": item?.notes = value
            case "link": item?.link = value
            default: break
            }
        }
    }
}
