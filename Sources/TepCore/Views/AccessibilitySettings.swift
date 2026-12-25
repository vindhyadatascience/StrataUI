import Foundation

/// What a person has set up on the device to use it more easily, as hosts report it.
public struct AccessibilitySettings: OptionSet, Hashable, Sendable {
    public let rawValue: Int32
    public init(rawValue: Int32) { self.rawValue = rawValue }

    /// A screen reader is on.
    public static let screenReader = AccessibilitySettings(rawValue: 1)
    public static let reduceMotion = AccessibilitySettings(rawValue: 2)
    public static let increaseContrast = AccessibilitySettings(rawValue: 4)
    public static let boldText = AccessibilitySettings(rawValue: 8)
    public static let invertColors = AccessibilitySettings(rawValue: 16)
}

extension Reconciler {
    /// Tells the views and `UIAccessibility` what the person has set up. Hosts call it at the start and at each change.
    public func setAccessibility(_ settings: AccessibilitySettings) {
        UIAccessibility.take(settings)
        guard settings != accessibility else { return }
        accessibility = settings
        changeEnvironment {
            $0.accessibilityVoiceOverEnabled = settings.contains(.screenReader)
            $0.accessibilityEnabled = settings.contains(.screenReader)
            $0.accessibilityReduceMotion = settings.contains(.reduceMotion)
            $0.colorSchemeContrast = settings.contains(.increaseContrast) ? .increased : .standard
            $0.legibilityWeight = settings.contains(.boldText) ? .bold : nil
            $0.accessibilityInvertColors = settings.contains(.invertColors)
        }
    }
}

#if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
import UIKit

private extension UIAccessibility {
    @MainActor static func take(_ settings: AccessibilitySettings) {}
}
#else
extension UIAccessibility {
    nonisolated public static let voiceOverStatusDidChangeNotification = NSNotification.Name("UIAccessibilityVoiceOverStatusDidChangeNotification")
    nonisolated public static let reduceMotionStatusDidChangeNotification = NSNotification.Name("UIAccessibilityReduceMotionStatusDidChangeNotification")
    nonisolated public static let darkerSystemColorsStatusDidChangeNotification = NSNotification.Name("UIAccessibilityDarkerSystemColorsStatusDidChangeNotification")
    nonisolated public static let boldTextStatusDidChangeNotification = NSNotification.Name("UIAccessibilityBoldTextStatusDidChangeNotification")
    nonisolated public static let invertColorsStatusDidChangeNotification = NSNotification.Name("UIAccessibilityInvertColorsStatusDidChangeNotification")

    /// Each window tells, and only the first changes anything.
    fileprivate static func take(_ settings: AccessibilitySettings) {
        var changed: [NSNotification.Name] = []
        func set(_ property: inout Bool, _ setting: AccessibilitySettings, _ name: NSNotification.Name) {
            guard property != settings.contains(setting) else { return }
            property.toggle()
            changed.append(name)
        }
        set(&isVoiceOverRunning, .screenReader, voiceOverStatusDidChangeNotification)
        set(&isReduceMotionEnabled, .reduceMotion, reduceMotionStatusDidChangeNotification)
        set(&isDarkerSystemColorsEnabled, .increaseContrast, darkerSystemColorsStatusDidChangeNotification)
        set(&isBoldTextEnabled, .boldText, boldTextStatusDidChangeNotification)
        set(&isInvertColorsEnabled, .invertColors, invertColorsStatusDidChangeNotification)
        for name in changed { NotificationCenter.default.post(name: name, object: nil) }
    }
}
#endif
