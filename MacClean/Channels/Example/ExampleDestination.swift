import CleanCore

enum ExampleDestination: String, CaseIterable, Identifiable {
    case trash
    case permanent

    var id: Self { self }

    var plan: CleanupPlan.Destination {
        switch self {
        case .trash: .trash
        case .permanent: .permanent(.trashContents)
        }
    }
}
