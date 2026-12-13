public struct CleanupServices: Sendable {
    public let trash: TrashService
    public let permanent: PermanentDeleteService
    public let ledger: SpaceLedger

    public init(trash: TrashService, permanent: PermanentDeleteService, ledger: SpaceLedger) {
        self.trash = trash
        self.permanent = permanent
        self.ledger = ledger
    }
}
