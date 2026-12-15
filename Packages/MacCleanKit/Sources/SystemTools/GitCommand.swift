import Foundation

public enum GitCommand {
    static let environment = [
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_OPTIONAL_LOCKS": "0",
        "GIT_TERMINAL_PROMPT": "0",
        "GIT_PAGER": "cat",
        "LC_ALL": "C"
    ]

    public static func invocation(_ git: URL, _ arguments: [String], timeout: Duration = .seconds(20)) -> ToolInvocation {
        ToolInvocation(
            git,
            ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null"] + arguments,
            environment: environment,
            timeout: timeout
        )
    }
}
