/// Cross-platform semantic icon mapping bridging Apple SF Symbols,
/// Windows Segoe Fluent Icons (WinUI 3 `FontIcon`), Linux Freedesktop / GNOME
/// symbolic icon names (GTK4 / libadwaita `GtkImage`), and Android Material Symbols
/// (Jetpack Compose `Icons.Rounded.*`).
public struct SemanticSymbol: Equatable, Hashable, Sendable {
    public let sfSymbol: String
    public let fluentGlyph: String
    public let freedesktopIconName: String
    public let materialIconName: String

    public init(
        sfSymbol: String,
        fluentGlyph: String,
        freedesktopIconName: String,
        materialIconName: String
    ) {
        self.sfSymbol = sfSymbol
        self.fluentGlyph = fluentGlyph
        self.freedesktopIconName = freedesktopIconName
        self.materialIconName = materialIconName
    }

    /// Standard lookup table for common mobile & desktop symbols.
    /// Unknown symbol names degrade gracefully to a neutral placeholder glyph/icon.
    public static func lookup(_ systemName: String) -> SemanticSymbol {
        table[systemName] ?? SemanticSymbol(
            sfSymbol: systemName,
            fluentGlyph: "\u{E946}",
            freedesktopIconName: "image-missing-symbolic",
            materialIconName: "help_outline"
        )
    }

    public static let table: [String: SemanticSymbol] = [
        "plus": SemanticSymbol(sfSymbol: "plus", fluentGlyph: "\u{E710}", freedesktopIconName: "list-add-symbolic", materialIconName: "add"),
        "minus": SemanticSymbol(sfSymbol: "minus", fluentGlyph: "\u{E738}", freedesktopIconName: "list-remove-symbolic", materialIconName: "remove"),
        "magnifyingglass": SemanticSymbol(sfSymbol: "magnifyingglass", fluentGlyph: "\u{E721}", freedesktopIconName: "system-search-symbolic", materialIconName: "search"),
        "gear": SemanticSymbol(sfSymbol: "gear", fluentGlyph: "\u{E713}", freedesktopIconName: "emblem-system-symbolic", materialIconName: "settings"),
        "gearshape": SemanticSymbol(sfSymbol: "gearshape", fluentGlyph: "\u{E713}", freedesktopIconName: "emblem-system-symbolic", materialIconName: "settings"),
        "sidebar.left": SemanticSymbol(sfSymbol: "sidebar.left", fluentGlyph: "\u{E700}", freedesktopIconName: "sidebar-show-symbolic", materialIconName: "menu"),
        "chevron.left": SemanticSymbol(sfSymbol: "chevron.left", fluentGlyph: "\u{E76B}", freedesktopIconName: "go-previous-symbolic", materialIconName: "chevron_left"),
        "chevron.right": SemanticSymbol(sfSymbol: "chevron.right", fluentGlyph: "\u{E76C}", freedesktopIconName: "go-next-symbolic", materialIconName: "chevron_right"),
        "xmark": SemanticSymbol(sfSymbol: "xmark", fluentGlyph: "\u{E711}", freedesktopIconName: "window-close-symbolic", materialIconName: "close"),
        "checkmark": SemanticSymbol(sfSymbol: "checkmark", fluentGlyph: "\u{E73E}", freedesktopIconName: "object-select-symbolic", materialIconName: "check"),
        "trash": SemanticSymbol(sfSymbol: "trash", fluentGlyph: "\u{E74D}", freedesktopIconName: "user-trash-symbolic", materialIconName: "delete"),
        "square.and.arrow.up": SemanticSymbol(sfSymbol: "square.and.arrow.up", fluentGlyph: "\u{E72D}", freedesktopIconName: "document-send-symbolic", materialIconName: "share"),
        "doc": SemanticSymbol(sfSymbol: "doc", fluentGlyph: "\u{E8A5}", freedesktopIconName: "text-x-generic-symbolic", materialIconName: "description"),
        "folder": SemanticSymbol(sfSymbol: "folder", fluentGlyph: "\u{E8B7}", freedesktopIconName: "folder-symbolic", materialIconName: "folder"),
        "arrow.clockwise": SemanticSymbol(sfSymbol: "arrow.clockwise", fluentGlyph: "\u{E72C}", freedesktopIconName: "view-refresh-symbolic", materialIconName: "refresh"),
        "info.circle": SemanticSymbol(sfSymbol: "info.circle", fluentGlyph: "\u{E946}", freedesktopIconName: "dialog-information-symbolic", materialIconName: "info"),
        "exclamationmark.triangle": SemanticSymbol(sfSymbol: "exclamationmark.triangle", fluentGlyph: "\u{E7BA}", freedesktopIconName: "dialog-warning-symbolic", materialIconName: "warning"),
        "person.circle": SemanticSymbol(sfSymbol: "person.circle", fluentGlyph: "\u{E77B}", freedesktopIconName: "avatar-default-symbolic", materialIconName: "account_circle"),
        "star": SemanticSymbol(sfSymbol: "star", fluentGlyph: "\u{E734}", freedesktopIconName: "non-starred-symbolic", materialIconName: "star_border"),
        "star.fill": SemanticSymbol(sfSymbol: "star.fill", fluentGlyph: "\u{E735}", freedesktopIconName: "starred-symbolic", materialIconName: "star"),
        "list.bullet": SemanticSymbol(sfSymbol: "list.bullet", fluentGlyph: "\u{E8FD}", freedesktopIconName: "view-list-symbolic", materialIconName: "format_list_bulleted"),
        "square.grid.2x2": SemanticSymbol(sfSymbol: "square.grid.2x2", fluentGlyph: "\u{F0E2}", freedesktopIconName: "view-grid-symbolic", materialIconName: "grid_view"),
        "chart.bar": SemanticSymbol(sfSymbol: "chart.bar", fluentGlyph: "\u{E9D2}", freedesktopIconName: "utilities-system-monitor-symbolic", materialIconName: "bar_chart"),
        "slider.horizontal.3": SemanticSymbol(sfSymbol: "slider.horizontal.3", fluentGlyph: "\u{E9E9}", freedesktopIconName: "preferences-other-symbolic", materialIconName: "tune"),
        "house": SemanticSymbol(sfSymbol: "house", fluentGlyph: "\u{E80F}", freedesktopIconName: "go-home-symbolic", materialIconName: "home"),
    ]
}
