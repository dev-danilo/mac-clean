import Scanners
import SwiftUI

struct JunkRowLabel: View {
    let row: JunkRow

    var body: some View {
        switch row {
        case .category(let category):
            Label(category.title, systemImage: category.symbolName)
        case .item(let item):
            JunkItemLabel(item: item)
        }
    }
}
