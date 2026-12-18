/// Cross-platform semantic icon mapping bridging Apple SF Symbols,
/// Windows Segoe Fluent Icons (WinUI 3 `FontIcon`), and Linux Freedesktop / GNOME
/// symbolic icon names (GTK4 / libadwaita `GtkImage`).
public struct SemanticSymbol: Equatable, Hashable, Sendable {
    public let sfSymbol: String
    public let fluentGlyph: String
    public let freedesktopIconName: String

    public init(sfSymbol: String, fluentGlyph: String, freedesktopIconName: String) {
        self.sfSymbol = sfSymbol
        self.fluentGlyph = fluentGlyph
        self.freedesktopIconName = freedesktopIconName
    }

    /// Standard lookup table for common mobile & desktop symbols.
    /// Unknown symbol names degrade gracefully to a neutral placeholder glyph/icon.
    public static func lookup(_ systemName: String) -> SemanticSymbol {
        table[systemName] ?? SemanticSymbol(
            sfSymbol: systemName,
            fluentGlyph: "\u{E946}",
            freedesktopIconName: "image-missing-symbolic"
        )
    }

    public static let table: [String: SemanticSymbol] = [
        "plus": SemanticSymbol(sfSymbol: "plus", fluentGlyph: "\u{E710}", freedesktopIconName: "list-add-symbolic"),
        "minus": SemanticSymbol(sfSymbol: "minus", fluentGlyph: "\u{E738}", freedesktopIconName: "list-remove-symbolic"),
        "magnifyingglass": SemanticSymbol(sfSymbol: "magnifyingglass", fluentGlyph: "\u{E721}", freedesktopIconName: "system-search-symbolic"),
        "gear": SemanticSymbol(sfSymbol: "gear", fluentGlyph: "\u{E713}", freedesktopIconName: "emblem-system-symbolic"),
        "gearshape": SemanticSymbol(sfSymbol: "gearshape", fluentGlyph: "\u{E713}", freedesktopIconName: "emblem-system-symbolic"),
        "sidebar.left": SemanticSymbol(sfSymbol: "sidebar.left", fluentGlyph: "\u{E700}", freedesktopIconName: "sidebar-show-symbolic"),
        "chevron.left": SemanticSymbol(sfSymbol: "chevron.left", fluentGlyph: "\u{E76B}", freedesktopIconName: "go-previous-symbolic"),
        "chevron.right": SemanticSymbol(sfSymbol: "chevron.right", fluentGlyph: "\u{E76C}", freedesktopIconName: "go-next-symbolic"),
        "xmark": SemanticSymbol(sfSymbol: "xmark", fluentGlyph: "\u{E711}", freedesktopIconName: "window-close-symbolic"),
        "checkmark": SemanticSymbol(sfSymbol: "checkmark", fluentGlyph: "\u{E73E}", freedesktopIconName: "object-select-symbolic"),
        "trash": SemanticSymbol(sfSymbol: "trash", fluentGlyph: "\u{E74D}", freedesktopIconName: "user-trash-symbolic"),
        "square.and.arrow.up": SemanticSymbol(sfSymbol: "square.and.arrow.up", fluentGlyph: "\u{E72D}", freedesktopIconName: "document-send-symbolic"),
        "doc": SemanticSymbol(sfSymbol: "doc", fluentGlyph: "\u{E8A5}", freedesktopIconName: "text-x-generic-symbolic"),
        "folder": SemanticSymbol(sfSymbol: "folder", fluentGlyph: "\u{E8B7}", freedesktopIconName: "folder-symbolic"),
        "arrow.clockwise": SemanticSymbol(sfSymbol: "arrow.clockwise", fluentGlyph: "\u{E72C}", freedesktopIconName: "view-refresh-symbolic"),
        "info.circle": SemanticSymbol(sfSymbol: "info.circle", fluentGlyph: "\u{E946}", freedesktopIconName: "dialog-information-symbolic"),
        "exclamationmark.triangle": SemanticSymbol(sfSymbol: "exclamationmark.triangle", fluentGlyph: "\u{E7BA}", freedesktopIconName: "dialog-warning-symbolic"),
        "person.circle": SemanticSymbol(sfSymbol: "person.circle", fluentGlyph: "\u{E77B}", freedesktopIconName: "avatar-default-symbolic"),
        "star": SemanticSymbol(sfSymbol: "star", fluentGlyph: "\u{E734}", freedesktopIconName: "non-starred-symbolic"),
        "star.fill": SemanticSymbol(sfSymbol: "star.fill", fluentGlyph: "\u{E735}", freedesktopIconName: "starred-symbolic"),
        "list.bullet": SemanticSymbol(sfSymbol: "list.bullet", fluentGlyph: "\u{E8FD}", freedesktopIconName: "view-list-symbolic"),
        "square.grid.2x2": SemanticSymbol(sfSymbol: "square.grid.2x2", fluentGlyph: "\u{F0E2}", freedesktopIconName: "view-grid-symbolic"),
        "chart.bar": SemanticSymbol(sfSymbol: "chart.bar", fluentGlyph: "\u{E9D2}", freedesktopIconName: "utilities-system-monitor-symbolic"),
        "slider.horizontal.3": SemanticSymbol(sfSymbol: "slider.horizontal.3", fluentGlyph: "\u{E9E9}", freedesktopIconName: "preferences-other-symbolic"),
    ]
}
