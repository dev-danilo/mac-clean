struct ListedDirectory<Token: Sendable>: Sendable {
    let directory: PendingDirectory<Token>
    let listing: DirectoryListing?
}
