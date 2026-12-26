// Names for hardware and services that only Apple devices have. As on an iPhone without a pencil, they do nothing, so an
// app needs no conditions around them. docs/AppleFrameworks.md lists the names that are left out, and why.

import Foundation

// MARK: Pencil

public struct PencilHoverPose: Hashable, Sendable {
    public let location: CGPoint
    public let anchor: UnitPoint
    public let zDistance: CGFloat
    public let altitude: Angle
    public let azimuth: Angle
    public let roll: Angle
}

public struct PencilDoubleTapGestureValue: Hashable, Sendable {
    public let hoverPose: PencilHoverPose?
}

public struct PencilSqueezeGestureValue: Hashable, Sendable {
    public let hoverPose: PencilHoverPose?
}

public enum PencilSqueezeGesturePhase: Equatable, Sendable {
    case active(PencilSqueezeGestureValue)
    case ended(PencilSqueezeGestureValue)
    case failed
}

public struct PencilPreferredAction: Hashable, Sendable {
    private let name: String

    public static let switchEraser = PencilPreferredAction(name: "switchEraser")
    public static let switchPrevious = PencilPreferredAction(name: "switchPrevious")
    public static let showColorPalette = PencilPreferredAction(name: "showColorPalette")
    public static let showInkAttributes = PencilPreferredAction(name: "showInkAttributes")
    public static let showContextualPalette = PencilPreferredAction(name: "showContextualPalette")
    public static let runSystemShortcut = PencilPreferredAction(name: "runSystemShortcut")
    public static let ignore = PencilPreferredAction(name: "ignore")
}

extension View {
    /// Only an Apple Pencil is tapped twice. The action never runs here.
    nonisolated public func onPencilDoubleTap(perform action: @escaping (_ value: PencilDoubleTapGestureValue) -> Void) -> some View { self }

    /// Only an Apple Pencil is squeezed. The action never runs here.
    nonisolated public func onPencilSqueeze(perform action: @escaping (_ phase: PencilSqueezeGesturePhase) -> Void) -> some View { self }
}

// MARK: Watch and system services

public struct HandGestureShortcut: Sendable, Equatable {
    private let name: String

    public static let primaryAction = HandGestureShortcut(name: "primaryAction")
}

extension View {
    /// For the double tap of an Apple Watch.
    nonisolated public func handGestureShortcut(_ shortcut: HandGestureShortcut, isEnabled: Bool = true) -> some View { self }

    /// For Apple's own measuring of how an app is used.
    nonisolated public func interactionActivityTrackingTag(_ tag: String) -> some View { self }

    /// For Assistive Access, a mode of iPhones and iPads.
    nonisolated public func assistiveAccessNavigationIcon(_ icon: Image) -> some View { self }
    nonisolated public func assistiveAccessNavigationIcon(systemImage: String) -> some View { self }
}

/// The app's scene in Assistive Access, a mode of iPhones and iPads. It is never shown here.
public struct AssistiveAccess<Content: View>: Scene, _SceneContentProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public init(@ViewBuilder content: () -> Content) {}

    func _extractPrimarySceneView() -> AnyView? { nil }
}

private struct IsSceneCapturedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    public var preferredPencilDoubleTapAction: PencilPreferredAction { .ignore }
    public var preferredPencilSqueezeAction: PencilPreferredAction { .ignore }

    /// Whether the screen is recorded or mirrored. No host tells of that, so it is false unless the app sets it.
    public var isSceneCaptured: Bool {
        get { self[IsSceneCapturedKey.self] }
        set { self[IsSceneCapturedKey.self] = newValue }
    }

    /// Whether the app can show scenes on another device, as a Mac does on Apple Vision Pro.
    public var supportsRemoteScenes: Bool { false }
}
