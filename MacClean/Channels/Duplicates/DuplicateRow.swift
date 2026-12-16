import Scanners

enum DuplicateRow: Sendable {
    case group(name: String, count: Int)
    case copy(CandidateFile, isKept: Bool, isClone: Bool)
    case photo(SimilarPhoto, isKept: Bool)
}

enum DuplicateMode: CaseIterable {
    case copies
    case photos
}

enum DuplicateFilter: CaseIterable {
    case all
    case videos
    case photos
    case installers
    case documents

    func accepts(pathExtension: String) -> Bool {
        let kind = FileKind.classify(pathExtension: pathExtension)
        return switch self {
        case .all: true
        case .videos: kind == .video
        case .photos: kind == .image
        case .installers: kind == .diskImage || ["pkg", "mpkg", "zip", "xip"].contains(pathExtension.lowercased())
        case .documents: kind == .document
        }
    }
}
