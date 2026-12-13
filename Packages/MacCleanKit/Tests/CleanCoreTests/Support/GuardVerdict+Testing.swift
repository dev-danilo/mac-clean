import CleanCore

extension GuardVerdict {
    var allowedPath: String? {
        if case .allowed(let url) = self { url.path(percentEncoded: false) } else { nil }
    }
}
