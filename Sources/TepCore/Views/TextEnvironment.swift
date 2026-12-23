// The text settings of a container, as environment values: `@Environment(\.lineLimit)`.

import Foundation

public extension EnvironmentValues {
    var lineLimit: Int? {
        get { inheritedStyles.lineLimit }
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
