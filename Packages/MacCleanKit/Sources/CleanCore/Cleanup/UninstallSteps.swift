public enum UninstallSteps {
    public static func make(
        app: RemovalRequest?,
        appNeedsFinder: Bool,
        userItems: [RemovalRequest],
        systemItems: [RemovalRequest],
        administratorPrompt: String
    ) -> [CleanupStep] {
        [
            CleanupStep(route: appNeedsFinder ? .trashWithFinder : .trash, requests: app.map { [$0] } ?? [], isPrerequisite: true),
            CleanupStep(route: .trash, requests: userItems),
            CleanupStep(route: .trashAsAdministrator(prompt: administratorPrompt), requests: systemItems)
        ]
    }
}
