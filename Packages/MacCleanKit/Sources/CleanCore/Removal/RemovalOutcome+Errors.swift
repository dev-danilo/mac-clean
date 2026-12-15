import SystemTools

extension RemovalOutcome {
    init(scriptError error: AppleScriptError) {
        if Task.isCancelled {
            self = .interrupted
            return
        }
        switch error {
        case .cancelled: self = .cancelled
        case .failed(let message): self = .failed(message)
        }
    }

    init(toolError error: ToolError) {
        switch error {
        case .cancelled, .timedOut: self = .interrupted
        case .launchFailed(let message): self = .failed(message)
        }
    }

    init(_ output: ToolOutput) {
        self = output.succeeded ? .removed : .failed(output.lastErrorLine)
    }
}

extension Array<RemovalRequest> {
    func entries(with outcome: RemovalOutcome) -> [RemovalReport.Entry] {
        map { RemovalReport.Entry(request: $0, outcome: outcome) }
    }
}
