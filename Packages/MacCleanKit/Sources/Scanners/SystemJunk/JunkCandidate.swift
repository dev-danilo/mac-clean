import Foundation

struct JunkCandidate: Sendable {
    var url: URL
    var isChecked: Bool
    var detail: JunkDetail?
    var removal = JunkItem.Removal.trash
    var holds: [WorktreeHold] = []

    init(url: URL, isChecked: Bool, detail: JunkDetail? = nil) {
        self.url = url
        self.isChecked = isChecked
        self.detail = detail
    }
}
