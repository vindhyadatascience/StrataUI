// Which of the app's windows people work in.

import Observation

/// Whether a window is in front, and since when. The views that read `appearsActive` are updated when it changes.
@Observable
final class _WindowActivity: @unchecked Sendable {
    /// The window that is in front, or was until another program's was.
    @MainActor private(set) static weak var front: _WindowActivity?
    @MainActor private static var clock = 0

    /// True until the host tells: some never do.
    private(set) var isActive = true
    /// Higher for a window that was in front later. 0 for one that never was.
    @ObservationIgnored private(set) var lastFront = 0

    @MainActor func set(_ isActive: Bool) {
        if self.isActive != isActive { self.isActive = isActive }
        guard isActive, Self.front !== self else { return }
        Self.front = self
        Self.clock += 1
        lastFront = Self.clock
        FocusedValuesStore.shared.windowChanged()
    }
}

private struct WindowActivityKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue: _WindowActivity? = nil
}

private struct AppearsActiveKey: EnvironmentKey {
    static let defaultValue: Bool? = nil
}

extension EnvironmentValues {
    var windowActivity: _WindowActivity? {
        get { self[WindowActivityKey.self] }
        set { self[WindowActivityKey.self] = newValue }
    }

    /// Whether the window looks like the one that people work in.
    public var appearsActive: Bool {
        get { self[AppearsActiveKey.self] ?? windowActivity?.isActive ?? true }
        set { self[AppearsActiveKey.self] = newValue }
    }
}
