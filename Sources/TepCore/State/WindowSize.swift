import Foundation

/// The size of a window, shared by the environments of everything in it. They find its new size
/// here after a resize, so only the views that read it have to be evaluated again.
final class WindowSize {
    var size: CGSize

    init(_ size: CGSize) {
        self.size = size
    }

    /// Whether a window's size was read since this was last set to false. The reconciler does
    /// that around the evaluation of each view, to find the ones that read it.
    nonisolated(unsafe) static var wasRead = false
}

/// The size of a `GeometryReader`, for what is in it. An object, so that a new size changes the
/// environment only of what reads it.
final class ContainerSize {
    var width: CGFloat?
    var height: CGFloat?

    var readWidth: CGFloat? {
        if width != nil { WindowSize.wasRead = true }
        return width
    }
    var readHeight: CGFloat? {
        if height != nil { WindowSize.wasRead = true }
        return height
    }
}

public extension EnvironmentValues {
    /// Current viewport size used by size-aware containers (`ViewThatFits`, custom `Layout`):
    /// the window's, or that of a container that knows its own.
    var viewportSize: CGSize {
        get { CGSize(width: viewportWidth, height: viewportHeight) }
        set {
            viewportWidth = newValue.width
            viewportHeight = newValue.height
        }
    }
}

extension EnvironmentValues {
    /// Whether the size of the window can be read from this.
    var hasWindowSize: Bool {
        (ownViewportWidth ?? container?.width) == nil || (ownViewportHeight ?? container?.height) == nil
    }

    /// Setting one side leaves the other the window's, without reading it.
    var viewportWidth: CGFloat {
        get { ownViewportWidth ?? container?.readWidth ?? sizeOfWindow.width }
        set { ownViewportWidth = newValue }
    }

    var viewportHeight: CGFloat {
        get { ownViewportHeight ?? container?.readHeight ?? sizeOfWindow.height }
        set { ownViewportHeight = newValue }
    }

    private var sizeOfWindow: CGSize {
        guard let windowSize else { return CGSize(width: 1024, height: 768) }
        WindowSize.wasRead = true
        return windowSize.size
    }

    /// Makes both sides those of `window`.
    mutating func follow(_ window: WindowSize) {
        windowSize = window
        ownViewportWidth = nil
        ownViewportHeight = nil
        container = nil
    }

    func follows(_ window: WindowSize) -> Bool {
        windowSize === window && ownViewportWidth == nil && ownViewportHeight == nil && container == nil
    }
}
