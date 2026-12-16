import Foundation

public enum VersionNumber {
    public static func isNewer(_ candidate: String, than installed: String) -> Bool {
        let left = components(candidate)
        let right = components(installed)
        guard !left.isEmpty, !right.isEmpty else { return false }
        for index in 0..<max(left.count, right.count) {
            let new = index < left.count ? left[index] : 0
            let old = index < right.count ? right[index] : 0
            if new != old {
                return new > old
            }
        }
        return false
    }

    private static func components(_ version: String) -> [Int] {
        var text = Substring(version.split(separator: ",").first ?? "")
        if text.first == "v" || text.first == "V" {
            text = text.dropFirst()
        }
        let parts = text.split { $0 == "." || $0 == "-" || $0 == "_" || $0 == " " || $0 == "(" || $0 == ")" }
        var numbers: [Int] = []
        for part in parts {
            guard let number = Int(part) else { break }
            numbers.append(number)
        }
        return numbers
    }
}
