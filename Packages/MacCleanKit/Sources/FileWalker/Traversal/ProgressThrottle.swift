struct ProgressThrottle {
    var interval = Duration.milliseconds(100)

    private var lastEmission: ContinuousClock.Instant?

    mutating func shouldEmit(at now: ContinuousClock.Instant = .now) -> Bool {
        if let lastEmission, now - lastEmission < interval {
            return false
        }
        lastEmission = now
        return true
    }
}
