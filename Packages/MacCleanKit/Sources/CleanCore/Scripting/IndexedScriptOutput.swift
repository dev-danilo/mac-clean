struct IndexedScriptOutput {
    struct Line: Equatable {
        let code: Int
        let message: String
    }

    static func parse(_ output: String) -> [Int: Line] {
        var lines: [Int: Line] = [:]
        for line in output.split(separator: "\n") {
            let fields = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard fields.count >= 2, let index = Int(fields[0]), let code = Int(fields[1]) else { continue }
            lines[index] = Line(code: code, message: fields.count == 3 ? String(fields[2]) : "")
        }
        return lines
    }
}
