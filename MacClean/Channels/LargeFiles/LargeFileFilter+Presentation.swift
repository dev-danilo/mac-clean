import Foundation
import Scanners

extension FileKind {
    var title: LocalizedStringResource {
        switch self {
        case .video: "Video"
        case .audio: "Audio"
        case .image: "Images"
        case .archive: "Archives"
        case .diskImage: "Disk Images"
        case .document: "Documents"
        case .other: "Other"
        }
    }
}

extension LargeFileFilter.Age {
    var title: LocalizedStringResource {
        switch self {
        case .any: "Any Age"
        case .threeMonths: "Not Opened in 3 Months"
        case .sixMonths: "Not Opened in 6 Months"
        case .oneYear: "Not Opened in a Year"
        }
    }
}

extension LargeFileFilter.Order {
    var title: LocalizedStringResource {
        switch self {
        case .largestFirst: "Largest First"
        case .mostForgottenFirst: "Most Forgotten First"
        case .name: "Name"
        }
    }
}
