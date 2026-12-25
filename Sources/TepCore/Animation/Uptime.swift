/// Seconds since the first time it was asked for, without those that the computer slept.
///
/// `ProcessInfo.systemUptime` changes only every 16 ms on Windows, so that movements would go in uneven steps.
enum Uptime {
    private static let start = SuspendingClock.now

    static func now() -> Double {
        let passed = (SuspendingClock.now - start).components
        return Double(passed.seconds) + Double(passed.attoseconds) / 1e18
    }
}
