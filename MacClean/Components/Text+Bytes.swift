import SwiftUI

extension Text {
    init(bytes: UInt64) {
        self.init(Int64(clamping: bytes), format: .byteCount(style: .file))
    }

    init(bytes: Int64) {
        self.init(bytes, format: .byteCount(style: .file))
    }
}
