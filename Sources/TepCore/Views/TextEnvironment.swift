// The text settings of a container, as environment values: `@Environment(\.lineLimit)`.

import Foundation

private struct AllowsTighteningKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

public extension EnvironmentValues {
    var allowsTightening: Bool {
        get { self[AllowsTighteningKey.self] }
        set { self[AllowsTighteningKey.self] = newValue }
    }

    var lineLimit: Int? {
        get { inheritedStyles.lineLimit == 0 ? nil : inheritedStyles.lineLimit }
        set { inheritedStyles.lineLimit = newValue }
    }

    var multilineTextAlignment: TextAlignment {
        get { inheritedStyles.textAlignment ?? .leading }
        set { inheritedStyles.textAlignment = newValue }
    }

    var truncationMode: Text.TruncationMode {
        get { inheritedStyles.truncationMode ?? .tail }
        set { inheritedStyles.truncationMode = newValue }
    }

    var minimumScaleFactor: CGFloat {
        get { CGFloat(inheritedStyles.minimumScaleFactor ?? 1) }
        set { inheritedStyles.minimumScaleFactor = Double(newValue) }
    }

    var lineSpacing: CGFloat {
        get { CGFloat(inheritedStyles.lineSpacing ?? 0) }
        set { inheritedStyles.lineSpacing = Double(newValue) }
    }

    var textCase: Text.Case? {
        get { inheritedStyles.textCase ?? nil }
        set { inheritedStyles.textCase = .some(newValue) }
    }
}
