import Foundation
import UniformTypeIdentifiers

public enum FileKind: String, CaseIterable, Sendable {
    case video
    case audio
    case image
    case archive
    case diskImage
    case document
    case other

    public static func classify(pathExtension: String) -> FileKind {
        let lowered = pathExtension.lowercased()
        if Self.diskImageExtensions.contains(lowered) {
            return .diskImage
        }
        guard let type = UTType(filenameExtension: lowered) else { return .other }
        if type.conforms(to: .movie) || type.conforms(to: .video) {
            return .video
        }
        if type.conforms(to: .audio) {
            return .audio
        }
        if type.conforms(to: .image) {
            return .image
        }
        if type.conforms(to: .archive) {
            return .archive
        }
        if type.conforms(to: .content) {
            return .document
        }
        return .other
    }

    private static let diskImageExtensions: Set<String> = ["dmg", "iso", "sparseimage", "sparsebundle", "img", "cdr"]
}
