import Foundation
import TepCore

#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
#endif

/// What `makeNativeView` of a `TepNativeViewRepresentable` returns to show a GTK widget of its own.
@MainActor
public protocol TepGTKWidget: AnyObject {
    /// A `GtkWidget *`, always the same one. The view that it is in keeps it.
    var gtkWidget: UnsafeMutableRawPointer { get }
}

/// Builds scoped GTK4 CSS rules for a widget from its `WidgetProperties`.
/// Exposed publicly so styling output can be unit-tested on macOS, Linux, and Windows.
public enum GTK4StyleRenderer {
    public enum ColorRole: Sendable {
        case foreground
        case background
    }

    /// Every window's styles apply to the whole display, and every window counts its widgets from 1,
    /// so windows after the first (0) have their number in the name.
    public static func cssClass(for handle: WidgetHandle, inWindow window: Int = 0) -> String {
        window == 0 ? "tepui-w-\(handle.rawValue)" : "tepui-w\(window)-\(handle.rawValue)"
    }

    /// Maps SwiftUI semantic typography (`Font.TextStyle`, `.monospaced`, `.monospacedDigit()`)
    /// and `.secondary` foreground style to native libadwaita 1.6+ CSS classes so widgets obey
    /// GNOME's system type scale, Text Scaling Factor, and High Contrast mode.
    public static func adwaitaCSSClasses(
        for properties: WidgetProperties,
        kind: WidgetKind? = nil
    ) -> [String] {
        var classes: [String] = []
        if let font = properties.font {
            if let style = font.style {
                switch style {
                case .largeTitle:
                    classes.append("title-1")
                case .title:
                    classes.append("title-2")
                case .title2:
                    classes.append("title-3")
                case .title3:
                    classes.append("title-4")
                case .headline:
                    classes.append("heading")
                case .body, .subheadline, .callout:
                    classes.append("body")
                case .footnote, .caption, .caption2:
                    if font.fontWeight == .semibold || font.fontWeight == .bold {
                        classes.append("caption-heading")
                    } else {
                        classes.append("caption")
                    }
                }
            }
            if font.design == .monospaced {
                classes.append("monospace")
            }
        }
        if properties.isMonospacedDigit == true {
            classes.append("numeric")
        }
        if let fg = properties.foregroundColor,
           isDefaultSecondaryForeground(fg, kind: kind) {
            classes.append("dimmed")
        }
        return classes
    }

    private static func isDefaultSecondaryForeground(_ fg: ColorValue, kind: WidgetKind?) -> Bool {
        guard fg.semantic == .secondary, kind != .shape else { return false }
        return abs(fg.opacity - ColorValue.secondary.opacity) < 0.01 || fg.opacity >= 0.999
    }

    private static func defaultWeight(for style: Font.TextStyle) -> Font.Weight {
        switch style {
        case .largeTitle, .title, .title2, .title3, .headline:
            return .semibold
        default:
            return .regular
        }
    }

    /// The name in CSS and Pango. It shows in fonts that have such letters, and others keep theirs.
    static func stretch(_ width: Font.Width) -> String {
        switch width.value {
        case ..<(-0.375): "extra-condensed"
        case ..<(-0.0625): "condensed"
        case ..<0.0625: "normal"
        default: "expanded"
        }
    }

    /// SwiftUI's sizes are in the units of its layout, 96 to an inch here, and typographic points are 72 to an inch.
    /// GTK gets those, not pixels, as only they grow with the desktop's setting for large text.
    static func typographicPoints(_ size: Double) -> Double { size * 0.75 }

    /// Whether what is turned in space can be drawn. GTK's software renderer, which also makes the pictures of
    /// `ImageRenderer`, fills its place with pink instead; then things only get narrower.
    nonisolated(unsafe) static var drawsInSpace = true

    /// As in CSS, a point is a row here, and the third column is for perspective.
    static func cssTransforms(of matrix: ProjectionTransform) -> [String] {
        if !matrix.isAffine, drawsInSpace {
            let m = matrix.parts.map { String(format: "%.8f", $0) }
            return ["matrix3d(\(m[0]), \(m[1]), 0, \(m[2]), \(m[3]), \(m[4]), 0, \(m[5]), 0, 0, 1, 0, \(m[6]), \(m[7]), 0, \(m[8]))"]
        }
        // GTK takes `matrix()` and `skew()` for ones in space. Turned, stretched and turned again is the same.
        let flat = matrix.affine
        let (a, b, c, d) = (Double(flat.a), Double(flat.b), Double(flat.c), Double(flat.d))
        let turn = ((a + d) * (a + d) + (b - c) * (b - c)).squareRoot() / 2, stretch = ((a - d) * (a - d) + (b + c) * (b + c)).squareRoot() / 2
        let first = atan2(b + c, a - d), second = atan2(b - c, a + d), degrees = 90 / Double.pi
        return [
            "translate(\(Double(flat.tx))px, \(Double(flat.ty))px)", "rotate(\((second + first) * degrees)deg)",
            "scale(\(turn + stretch), \(turn - stretch))", "rotate(\((second - first) * degrees)deg)",
        ]
    }

    private static func cssTurn(_ degrees: Double, around axis: String) -> String {
        if drawsInSpace { return "perspective(600px) rotate\(axis)(\(degrees)deg)" }
        let part = cos(degrees * .pi / 180)
        return axis == "X" ? "scale(1, \(part))" : "scale(\(part), 1)"
    }

    public static func cssRules(
        for properties: WidgetProperties,
        handle: WidgetHandle,
        inWindow window: Int = 0,
        kind: WidgetKind? = nil,
        textZoomScale: Double = 1.0
    ) -> String {
        var declarations: [String] = []

        if let font = properties.font {
            if let style = font.style {
                // Semantic text styles use native libadwaita CSS classes (.title-1..4, .heading,
                // .body, .caption) instead of hardcoded Apple pt sizes; only override weight when
                // explicitly customized beyond the style's default.
                if font.fontWeight != defaultWeight(for: style) {
                    declarations.append("font-weight: \(cssFontWeight(font.fontWeight));")
                }
            } else {
                declarations.append(String(format: "font-size: %gpt;", typographicPoints(font.pointSize * textZoomScale)))
                declarations.append("font-weight: \(cssFontWeight(font.fontWeight));")
            }
            if let width = font.fontWidth { declarations.append("font-stretch: \(stretch(width));") }
            if font.design == .serif {
                declarations.append("font-family: serif;")
            } else if font.design == .monospaced && font.style == nil {
                declarations.append("font-family: monospace;")
            }
        }
        if properties.isBold == true {
            declarations.append("font-weight: 700;")
        }
        if properties.isItalic == true || properties.font?.isItalic == true {
            declarations.append("font-style: italic;")
        }
        if let lineSpacing = properties.lineSpacing, lineSpacing > 0 {
            let basePt = max(properties.font?.pointSize ?? 11.0, 1.0)
            let ratio = (basePt + lineSpacing) / basePt
            declarations.append(String(format: "line-height: %.2f;", ratio))
        }
        if let tracking = properties.tracking, abs(tracking) > 0.001, kind != .text {
            declarations.append(String(format: "letter-spacing: %.2fpx;", tracking))
        }

        if let fg = properties.foregroundColor {
            let handledByDimmedClass = isDefaultSecondaryForeground(fg, kind: kind)
            if !handledByDimmedClass && (fg.semantic != .primary || fg.opacity < 0.999) {
                declarations.append("color: \(cssColor(fg, role: .foreground));")
            }
        }

        if let bg = properties.backgroundColor ?? (kind == .colorPicker ? nil : properties.color) {
            declarations.append("background-color: \(cssColor(bg, role: .background));")
        }

        if (properties.paddingInsideBackground == true || properties.paddingInsideFrame == true),
           let padding = properties.padding {
            let t = Int(padding.top.rounded())
            let r = Int(padding.trailing.rounded())
            let b = Int(padding.bottom.rounded())
            let l = Int(padding.leading.rounded())
            declarations.append("padding: \(t)px \(r)px \(b)px \(l)px;")
        }

        if let stops = properties.gradientStops, stops.count >= 2 {
            let stopCSS = stops.map { "\(cssColor($0.color)) \(Int(($0.location * 100).rounded()))%" }.joined(separator: ", ")
            if kind == .radialGradient {
                let cx = Int(((properties.gradientStart?.x ?? 0.5) * 100).rounded())
                let cy = Int(((properties.gradientStart?.y ?? 0.5) * 100).rounded())
                declarations.append("background-image: radial-gradient(circle at \(cx)% \(cy)%, \(stopCSS));")
            } else {
                let direction = cssGradientDirection(
                    start: properties.gradientStart,
                    end: properties.gradientEnd
                )
                declarations.append("background-image: linear-gradient(\(direction), \(stopCSS));")
            }
        }

        if let borderColor = properties.borderColor ?? properties.strokeColor,
           let borderWidth = properties.borderWidth ?? properties.strokeWidth {
            declarations.append("border: \(Int(borderWidth.rounded()))px solid \(cssColor(borderColor));")
        }

        if let shape = properties.buttonBorderShape {
            let radius = shape == "capsule" || shape == "circle" ? 9999 : Int(shape.split(separator: "(").last.flatMap { Double($0.dropLast()) } ?? 8)
            declarations.append("border-radius: \(radius)px;")
        } else if properties.shapeKind == "circle" || properties.shapeKind == "capsule" {
            declarations.append("border-radius: 9999px;")
        } else if properties.shapeKind == "ellipse" {
            declarations.append("border-radius: 50%;")
        } else if let radius = properties.cornerRadius, radius > 0 {
            declarations.append("border-radius: \(Int(min(radius, 999).rounded()))px;")
        }

        var filterParts: [String] = []
        if let shadowRadius = properties.shadowRadius, shadowRadius > 0 {
            let sx = Int((properties.shadowX ?? 0).rounded())
            let sy = Int((properties.shadowY ?? 0).rounded())
            let sr = Int(shadowRadius.rounded())
            let sc = cssColor(properties.shadowColor ?? .black)
            if kind == .text {
                declarations.append("text-shadow: \(sx)px \(sy)px \(sr)px \(sc);")
            } else if kind == .image {
                filterParts.append("drop-shadow(\(sx)px \(sy)px \(sr)px \(sc))")
            } else {
                declarations.append("box-shadow: \(sx)px \(sy)px \(sr)px \(sc);")
            }
        }

        if let animName = properties.animationName, !animName.isEmpty {
            let ms = animationDurationMs(for: animName)
            let timing = animName.hasPrefix("linear") ? "linear" : "ease-in-out"
            declarations.append("transition: opacity \(ms)ms \(timing), background-color \(ms)ms \(timing), color \(ms)ms \(timing);")
        }

        var transformParts: [String] = []
        if properties.offsetX != nil || properties.offsetY != nil {
            let ox = properties.offsetX ?? 0
            let oy = properties.offsetY ?? 0
            transformParts.append("translate(\(ox)px, \(oy)px)")
        }
        if let x = properties.rotationX, abs(x) > 0.0001 { transformParts.append(cssTurn(x, around: "X")) }
        if let y = properties.rotationY, abs(y) > 0.0001 { transformParts.append(cssTurn(y, around: "Y")) }
        if let deg = properties.rotationDegrees, abs(deg) > 0.0001 {
            transformParts.append("rotate(\(deg)deg)")
        }
        if properties.scaleX != nil || properties.scaleY != nil {
            let sx = properties.scaleX ?? 1.0
            let sy = properties.scaleY ?? 1.0
            transformParts.append("scale(\(sx), \(sy))")
        }
        if let matrix = properties.projection { transformParts += cssTransforms(of: matrix) }
        if !transformParts.isEmpty {
            declarations.append("transform: \(transformParts.joined(separator: " "));")
            if let anchor = properties.transformAnchor {
                declarations.append("transform-origin: \(anchor.x * 100)% \(anchor.y * 100)%;")
            }
        }
        if let blur = properties.blurRadius, blur > 0.01 {
            filterParts.append("blur(\(blur)px)")
        }
        for effect in properties.colorEffects ?? [] {
            switch effect.kind {
            case .saturation: filterParts.append("saturate(\(max(effect.amount, 0)))")
            // CSS multiplies where SwiftUI adds: black stays black.
            case .brightness: filterParts.append("brightness(\(max(1 + effect.amount, 0)))")
            case .contrast: filterParts.append("contrast(\(max(effect.amount, 0)))")
            case .invert: filterParts.append("invert(\(effect.amount))")
            case .hueRotation: filterParts.append("hue-rotate(\(effect.amount)deg)")
            case .multiply, .luminanceToAlpha: break // no filter of CSS: `tepui_widget_set_color_matrix`
            }
        }
        if !filterParts.isEmpty {
            declarations.append("filter: \(filterParts.joined(separator: " "));")
        }
        if properties.glassEffect == true {
            if properties.backgroundColor == nil {
                declarations.append("background-color: alpha(@card_bg_color, 0.72);")
            }
            if properties.borderColor == nil {
                declarations.append("border: 1px solid alpha(@borders, 0.35);")
            }
            if properties.cornerRadius == nil {
                declarations.append("border-radius: 12px;")
            }
        }
        if let matchedID = properties.matchedGeometryID, !matchedID.isEmpty {
            declarations.append("transition: all 220ms ease;")
        }

        let cls = cssClass(for: handle, inWindow: window)
        if let tint = properties.tintColor {
            let tintBg = cssColor(tint, role: .background)
            let tintFg = cssColor(tint, role: .foreground)
            declarations.append("--accent-bg-color: \(tintBg);")
            declarations.append("--accent-color: \(tintFg);")
        }
        var blocks: [String] = []
        if !declarations.isEmpty {
            blocks.append(".\(cls) { \(declarations.joined(separator: " ")) }")
        }
        if let tint = properties.tintColor {
            let tintCSS = cssColor(tint, role: .background)
            blocks.append(".\(cls):checked, .\(cls) switch:checked, .\(cls) highlight, .\(cls) progress { background-color: \(tintCSS); }")
        }
        // The bar above, the sheet around and the row of a view get a class of the view's own.
        if let color = properties.barBackground { blocks.append("headerbar.\(cls)-bar { background: \(cssColor(color, role: .background)); }") }
        if properties.sheetBackground != nil || properties.sheetCornerRadius != nil {
            let color = properties.sheetBackground.map { "background-color: \(cssColor($0, role: .background)); " } ?? ""
            let radius = properties.sheetCornerRadius.map { "border-radius: \(Int($0.rounded()))px; " } ?? ""
            blocks.append(".\(cls)-sheet sheet { \(color)\(radius)} .\(cls)-sheet sheet toolbarview, .\(cls)-sheet sheet headerbar { background: none; }")
        }
        if let color = properties.listRowBackground {
            blocks.append("row.tepui-list-row.\(cls)-row { background-color: \(cssColor(color, role: .background)); }")
        }
        if let color = properties.separatorTintBelow {
            blocks.append("list > row.tepui-list-row.\(cls)-row { border-bottom-color: \(cssColor(color, role: .background)); }")
        }
        if let color = properties.separatorTintAbove {
            blocks.append("list > row.tepui-list-row.\(cls)-next { border-bottom-color: \(cssColor(color, role: .background)); }")
        }
        if let insets = properties.listRowInsets {
            let sides = [insets.top, insets.trailing, insets.bottom, insets.leading].map { "\(Int(max(0, $0).rounded()))px" }
            blocks.append("list.tepui-list > row.tepui-list-row.\(cls)-row { padding: \(sides.joined(separator: " ")); }")
        }
        if let height = properties.minListRowHeight {
            // Without the padding, 8 above and below.
            blocks.append(".\(cls) row.tepui-list-row { min-height: \(Int(max(0, height - 16).rounded()))px; }")
        }
        if properties.hidesScrollBackground == true {
            let own = properties.backgroundColor == nil ? ".\(cls), " : ""
            blocks.append("\(own).\(cls) list, .\(cls) row, .\(cls) textview, .\(cls) text { background-color: transparent; box-shadow: none; }")
        }
        return blocks.joined(separator: " ")
    }

    /// Formats a SwiftUI `KeyboardShortcutDescriptor` into a GTK4 accelerator string
    /// (e.g. `.command` + `.shift` + `"r"` -> `"<Control><Shift>r"`).
    public static func gtkAccelerator(for shortcut: KeyboardShortcutDescriptor) -> String {
        var prefix = ""
        if shortcut.modifiers.contains(.command) || shortcut.modifiers.contains(.control) {
            prefix += "<Control>"
        }
        if shortcut.modifiers.contains(.shift) {
            prefix += "<Shift>"
        }
        if shortcut.modifiers.contains(.option) {
            prefix += "<Alt>"
        }
        // As on macOS, a plus also works without Shift, where it shares its key with the equals sign.
        if shortcut.key == "+" { return ["plus", "equal", "KP_Add"].map { prefix + $0 }.joined(separator: "|") }
        return prefix + keyName(shortcut.key)
    }

    /// GTK's name of a key. It doesn't take the character for most of them, and has no shortcut then.
    static func keyName(_ key: String) -> String {
        guard key.unicodeScalars.count == 1, let scalar = key.lowercased().unicodeScalars.first else { return key.lowercased() }
        if let name = keyNames[scalar] { return name }
        // F1 to F35.
        if (0xF704...0xF726).contains(scalar.value) { return "F\(scalar.value - 0xF703)" }
        #if os(Linux) && canImport(CGTK4Adwaita)
        if let name = gdk_keyval_name(gdk_unicode_to_keyval(scalar.value)) { return String(cString: name) }
        #endif
        return String(scalar)
    }

    private static let keyNames: [Unicode.Scalar: String] = [
        "\r": "Return", "\n": "Return", "\u{1B}": "Escape", " ": "space", "\t": "Tab", "\u{7F}": "BackSpace",
        "\u{F700}": "Up", "\u{F701}": "Down", "\u{F702}": "Left", "\u{F703}": "Right", "\u{F728}": "Delete", "\u{F729}": "Home",
        "\u{F72B}": "End", "\u{F72C}": "Page_Up", "\u{F72D}": "Page_Down", "\u{F739}": "Clear",
        ",": "comma", ".": "period", "/": "slash", "\\": "backslash", "-": "minus", "=": "equal", "+": "plus", "?": "question",
        ";": "semicolon", ":": "colon", "'": "apostrophe", "\"": "quotedbl", "`": "grave", "[": "bracketleft", "]": "bracketright",
    ]

    /// Resolved column/row track layout for `LazyVGrid` / `LazyHGrid`.
    public struct LazyGridTrackPlan: Equatable, Sendable {
        public let trackCount: Int
        public let fixedTrackSizes: [Int?]
        public let isHomogeneous: Bool

        public init(trackCount: Int, fixedTrackSizes: [Int?], isHomogeneous: Bool) {
            self.trackCount = trackCount
            self.fixedTrackSizes = fixedTrackSizes
            self.isHomogeneous = isHomogeneous
        }
    }

    /// Computes track count and fixed widths from `gridColumnSpecs` (`fixed:`, `flexible:`, `adaptive:`).
    public static func lazyGridTrackPlan(
        specs: [String]?,
        fallbackCount: Int?,
        availableSize: Double?,
        spacing: Double
    ) -> LazyGridTrackPlan {
        guard let specs, !specs.isEmpty else {
            let n = max(1, fallbackCount ?? 1)
            return LazyGridTrackPlan(trackCount: n, fixedTrackSizes: Array(repeating: nil, count: n), isHomogeneous: true)
        }
        if specs.count == 1, specs[0].hasPrefix("adaptive:") {
            let parts = specs[0].split(separator: "@")[0].split(separator: ":") // "…@leading,top": the cells' alignment
            let minSize = parts.count >= 2 ? (Double(parts[1]) ?? 80.0) : 80.0
            let avail = availableSize ?? 300.0
            let step = max(1.0, minSize + max(0.0, spacing))
            let cols = max(1, Int(floor((avail + max(0.0, spacing)) / step)))
            return LazyGridTrackPlan(trackCount: cols, fixedTrackSizes: Array(repeating: nil, count: cols), isHomogeneous: true)
        }
        var fixedSizes: [Int?] = []
        var anyFixed = false
        for spec in specs {
            if spec.hasPrefix("fixed:") {
                let parts = spec.split(separator: "@")[0].split(separator: ":")
                let w = parts.count >= 2 ? Int((Double(parts[1]) ?? 80.0).rounded()) : 80
                fixedSizes.append(max(1, w))
                anyFixed = true
            } else {
                fixedSizes.append(nil)
            }
        }
        return LazyGridTrackPlan(
            trackCount: max(1, fixedSizes.count),
            fixedTrackSizes: fixedSizes,
            isHomogeneous: !anyFixed
        )
    }

    /// Parses a SwiftUI `Animation.name` string (e.g. `"easeInOut(0.4)"`, `"spring"`, `"default"`)
    /// into a millisecond duration suitable for GTK4 CSS `transition:` rules.
    public static func animationDurationMs(for animationName: String) -> Int {
        if let openParen = animationName.firstIndex(of: "(") {
            let afterParen = animationName[animationName.index(after: openParen)...]
            let token = afterParen.prefix { $0.isNumber || $0 == "." }
            if let seconds = Double(token), seconds > 0 {
                return min(max(Int((seconds * 1000.0).rounded()), 50), 10_000)
            }
        }
        return animationName.lowercased().contains("spring") ? 500 : 350
    }

    /// Classifies a SwiftUI `ToolbarItemPlacement` raw value into its GTK4 toolbar slot.
    public static func toolbarSlot(for placement: String) -> String {
        switch placement {
        case "navigation", "navigationBarLeading", "cancellationAction":
            return "leading"
        case "principal":
            return "principal"
        case "titleMenu":
            return "titleMenu"
        case "bottomBar", "status":
            return "bottom"
        case "keyboard":
            return "hidden"
        default:
            return "trailing"
        }
    }

    /// Resolved GTK4 table column layout descriptor (fixed pixel width or flexible hexpand).
    public struct TableColumnSpec: Equatable, Sendable {
        public let title: String
        public let fixedWidth: Int?
        public let isExpand: Bool

        public init(title: String, fixedWidth: Int?, isExpand: Bool) {
            self.title = title
            self.fixedWidth = fixedWidth
            self.isExpand = isExpand
        }
    }

    /// Computes column header titles and widths from `WidgetProperties` for GTK4 `Table` rendering.
    public static func tableColumnLayout(for properties: WidgetProperties) -> [TableColumnSpec] {
        let titles = properties.columnTitles ?? []
        let widths = properties.tableColumnWidths ?? []
        return titles.enumerated().map { idx, title in
            let rawW = idx < widths.count ? widths[idx] : 0
            if rawW > 0 {
                return TableColumnSpec(title: title, fixedWidth: Int(rawW.rounded()), isExpand: false)
            }
            return TableColumnSpec(title: title, fixedWidth: nil, isExpand: true)
        }
    }

    /// Partitions the direct children of a `.commands`-hosting root `VStack` into top-level
    /// command menus (`isCommandMenu == true`) and window content views.
    public static func partitionCommandMenuHost(
        children: [WidgetHandle],
        descriptors: [WidgetHandle: WidgetDescriptor]
    ) -> (menus: [WidgetHandle], content: [WidgetHandle]) {
        var menus: [WidgetHandle] = []
        var content: [WidgetHandle] = []
        for handle in children {
            if descriptors[handle]?.properties.isCommandMenu == true {
                menus.append(handle)
            } else {
                content.append(handle)
            }
        }
        return (menus, content)
    }

    static func cssFontWeight(_ weight: Font.Weight) -> Int {
        switch weight {
        case .ultraLight: return 100
        case .thin: return 200
        case .light: return 300
        case .regular: return 400
        case .medium: return 500
        case .semibold: return 600
        case .bold: return 700
        case .heavy: return 800
        case .black: return 900
        }
    }

    /// Resolves a `ColorValue` to GTK4 / libadwaita CSS. Theme-dependent semantic colors map to
    /// libadwaita named colors (`@window_fg_color`, `@window_bg_color`, `@view_bg_color`,
    /// `@card_bg_color`, `@headerbar_bg_color`, `@accent_color`, `@borders`) so widgets follow
    /// Light and Dark Mode live via `AdwStyleManager`.
    public static func cssColor(_ color: ColorValue, role: ColorRole = .foreground) -> String {
        switch color.semantic {
        case .primary:
            return color.opacity < 0.999 ? "alpha(@window_fg_color, \(color.opacity))" : "@window_fg_color"
        case .secondary:
            let alpha = min(1.0, max(0.0, 0.55 * (color.opacity / 0.7)))
            return "alpha(@window_fg_color, \(alpha))"
        case .tertiary:
            let alpha = color.opacity < 0.4 ? color.opacity : 0.38
            return "alpha(@window_fg_color, \(alpha))"
        case .accent:
            let token = role == .background ? "@accent_bg_color" : "@accent_color"
            return color.opacity < 0.999 ? "alpha(\(token), \(color.opacity))" : token
        case .background:
            return color.opacity < 0.999 ? "alpha(@window_bg_color, \(color.opacity))" : "@window_bg_color"
        case .secondaryBackground:
            return color.opacity < 0.999 ? "alpha(@view_bg_color, \(color.opacity))" : "@view_bg_color"
        case .tertiaryBackground:
            return color.opacity < 0.999 ? "alpha(@card_bg_color, \(color.opacity))" : "@card_bg_color"
        case .material:
            return "alpha(@headerbar_bg_color, \(color.opacity))"
        case .separator:
            return "@borders"
        default:
            let r = Int((color.red * 255).rounded())
            let g = Int((color.green * 255).rounded())
            let b = Int((color.blue * 255).rounded())
            return "rgba(\(r), \(g), \(b), \(color.opacity))"
        }
    }

    private static func cssGradientDirection(start: UnitPoint?, end: UnitPoint?) -> String {
        guard let start, let end else { return "to right" }
        let dx = end.x - start.x
        let dy = end.y - start.y
        if abs(dx) < 0.01 && abs(dy) < 0.01 { return "to right" }
        if abs(dy) < 0.01 { return dx >= 0 ? "to right" : "to left" }
        if abs(dx) < 0.01 { return dy >= 0 ? "to bottom" : "to top" }
        let horizontal = dx >= 0 ? "right" : "left"
        let vertical = dy >= 0 ? "bottom" : "top"
        return "to \(vertical) \(horizontal)"
    }
}

#if os(Linux) && canImport(CGTK4Adwaita)
/// Heap-retained box holding a widget handle + unowned backend pointer for C GObject trampolines.
@MainActor
private final class GTKCallbackContext {
    let handle: WidgetHandle
    weak var backend: GTK4AdwaitaBackend?

    init(handle: WidgetHandle, backend: GTK4AdwaitaBackend) {
        self.handle = handle
        self.backend = backend
    }
}
#endif

/// Linux GTK4 + libadwaita backend (`libgtk-4`, `libadwaita-1`) driven from pure Swift
/// via direct C interop (`CGTK4Adwaita`).
///
/// On Linux with an active Wayland/X11/Xvfb display (`gtk_init_check()` succeeds), this backend
/// allocates and mutates live `GtkWidget` / `AdwNavigationSplitView` / `GtkCssProvider` instances
/// and connects real GObject signals (`clicked`, `notify::active`, `changed`) back to Swift.
@MainActor
public final class GTK4AdwaitaBackend: TepBackend {
    public let backendName = "GTK4+libadwaita"
    public var clipsToCircles: Bool { false }
    public var showsTransitionFrames: Bool { true }
    public var boxesFramedStacks: Bool { true }
    public var boxesFixedRatios: Bool { true }

    /// Whether a live GTK4 display server is initialized and backing widget handles.
    public private(set) var isLiveDisplayActive: Bool = false

    /// Maps a descriptor (including style variants like `.toggleStyle(.checkbox/.button)`)
    /// to its concrete GTK4 / libadwaita widget class name.
    public static func nativeWidgetName(for descriptor: WidgetDescriptor) -> String {
        if descriptor.kind == .toggle {
            switch descriptor.properties.toggleStyleName {
            case "checkbox": return "GtkCheckButton"
            case "button": return "GtkToggleButton"
            default: return "GtkSwitch"
            }
        }
        return nativeWidgetName(for: descriptor.kind)
    }

    /// Maps each logical SwiftUI control kind to its canonical GTK4 / libadwaita widget type.
    public static func nativeWidgetName(for kind: WidgetKind) -> String {
        switch kind {
        case .text: return "GtkLabel"
        case .button: return "GtkButton"
        case .toggle: return "GtkSwitch"
        case .textField: return "GtkEntry"
        case .secureField: return "GtkPasswordEntry"
        case .textEditor: return "GtkTextView"
        case .slider: return "GtkScale"
        case .stepper: return "GtkSpinButton"
        case .link: return "GtkLinkButton"
        case .image: return "GtkImage"
        case .progress: return "GtkSpinner"
        case .gauge: return "GtkLevelBar"
        case .divider: return "GtkSeparator"
        case .spacer: return "GtkBox(expand)"
        case .color: return "GtkDrawingArea"
        case .shape: return "GtkBox(.tepui-shape)"
        case .linearGradient: return "GtkDrawingArea(LinearGradient)"
        case .radialGradient: return "GtkDrawingArea(RadialGradient)"
        case .canvas: return "GtkDrawingArea(Cairo)"
        case .webView: return "WebKitWebView(WebKitGTK)"
        case .videoPlayer: return "GtkVideo"
        case .nativeHost: return "GtkWidget(NativeRepresentable)"
        case .picker: return "GtkDropDown"
        case .datePicker: return "GtkCalendar"
        case .colorPicker: return "GtkColorDialogButton"
        case .contentUnavailable: return "AdwStatusPage"
        case .vStack: return "GtkBox(GTK_ORIENTATION_VERTICAL)"
        case .hStack: return "GtkBox(GTK_ORIENTATION_HORIZONTAL)"
        case .zStack: return "GtkOverlay"
        case .grid: return "GtkBox(GTK_ORIENTATION_VERTICAL)"
        case .gridRow: return "GtkBox(GTK_ORIENTATION_HORIZONTAL)"
        case .lazyVGrid: return "GtkFlowBox(Vertical)"
        case .lazyHGrid: return "GtkFlowBox(Horizontal)"
        case .scrollView: return "GtkScrolledWindow"
        case .list: return "GtkListBox(.boxed-list)"
        case .table: return "GtkColumnView"
        case .tableRow: return "GtkBox(TableRow)"
        case .form: return "GtkBox(.tepui-form)"
        case .section: return "AdwPreferencesGroup"
        case .disclosureGroup: return "GtkExpander"
        case .groupBox: return "GtkFrame"
        case .menu: return "GtkMenuButton"
        case .navigationStack: return "AdwNavigationView"
        case .navigationSplitView: return "AdwNavigationSplitView"
        case .navigationLink: return "GtkButton(.flat)"
        case .hSplitView: return "GtkPaned(Horizontal)"
        case .vSplitView: return "GtkPaned(Vertical)"
        case .inspector: return "AdwOverlaySplitView"
        case .searchBar: return "GtkSearchEntry"
        case .swipeActions: return "GtkBox(SwipeActions)"
        case .tabView: return "AdwViewStack+AdwViewSwitcher"
        case .toolbar: return "AdwHeaderBar"
        case .group: return "GtkBox"
        case .window: return "AdwApplicationWindow"
        case .sheet: return "AdwDialog"
        case .popover: return "GtkPopover"
        case .alert: return "AdwAlertDialog"
        case .confirmationDialog: return "AdwAlertDialog(ActionSheet)"
        case .contextMenu: return "GtkPopoverMenu"
        }
    }

    /// Directories already registered with the display's `GtkIconTheme`.
    private static var registeredIconSearchPaths: Set<String> = []

    /// Registers app-bundled Freedesktop icon theme directories (such as
    /// `<executableDir>/share/icons` containing `hicolor/symbolic/apps/*.svg`) with GTK4's
    /// active `GtkIconTheme` so symbolic icons resolve seamlessly even in minimal containers
    /// or environments without `adwaita-icon-theme` installed.
    public static func registerBundledIconSearchPaths(additionalPaths: [String] = []) {
        var candidates: [String] = additionalPaths
        if let envPaths = ProcessInfo.processInfo.environment["TEPUI_ICON_SEARCH_PATH"], !envPaths.isEmpty {
            candidates.append(contentsOf: envPaths.split(separator: ":").map(String.init))
        }
        if let execURL = Bundle.main.executableURL?.resolvingSymlinksInPath() {
            let execDir = execURL.deletingLastPathComponent()
            candidates.append(execDir.appendingPathComponent("share/icons").path)
            candidates.append(execDir.deletingLastPathComponent().appendingPathComponent("share/icons").path)
            candidates.append(execDir.appendingPathComponent("icons").path)
        } else if let arg0 = CommandLine.arguments.first, !arg0.isEmpty {
            let execDir = URL(fileURLWithPath: arg0).resolvingSymlinksInPath().deletingLastPathComponent()
            candidates.append(execDir.appendingPathComponent("share/icons").path)
            candidates.append(execDir.deletingLastPathComponent().appendingPathComponent("share/icons").path)
            candidates.append(execDir.appendingPathComponent("icons").path)
        }
        if let resIcons = Bundle.main.resourceURL?.appendingPathComponent("icons").path {
            candidates.append(resIcons)
        }

        let fm = FileManager.default
        for raw in candidates where !raw.isEmpty {
            let normalized = URL(fileURLWithPath: raw).standardizedFileURL.path
            guard !registeredIconSearchPaths.contains(normalized) else { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: normalized, isDirectory: &isDir), isDir.boolValue else { continue }
            #if os(Linux) && canImport(CGTK4Adwaita)
            normalized.withCString { tepui_icon_theme_add_search_path($0) }
            #endif
            registeredIconSearchPaths.insert(normalized)
        }
    }

    /// Multi-step fallback chains for Freedesktop symbolic icon names.
    /// Each chain first tries Adwaita 48+ aliases when applicable and terminates in an icon
    /// embedded in `libgtk-4` / `libadwaita-1` GResources so minimal Linux environments
    /// without external icon themes still render semantically distinct symbolic icons.
    internal static let adwaitaIconFallbacks: [String: [String]] = [
        "accessories-calculator-symbolic": ["emoji-symbols-symbolic", "function-linear-symbolic"],
        "accessories-character-map-symbolic": ["emoji-symbols-symbolic", "text-x-generic-symbolic"],
        "accessories-dictionary-symbolic": ["x-office-document-symbolic", "folder-documents-symbolic", "text-x-generic-symbolic"],
        "accessories-text-editor-symbolic": ["text-x-generic-symbolic", "document-open-symbolic"],
        "action-unavailable-symbolic": ["dialog-error-symbolic", "changes-prevent-symbolic"],
        "airplane-mode-symbolic": ["emoji-travel-symbolic"],
        "alarm-symbolic": ["emoji-recent-symbolic", "document-open-recent-symbolic"],
        "application-exit-symbolic": ["window-close-symbolic"],
        "applications-development-symbolic": ["applications-engineering-symbolic", "system-run-symbolic"],
        "applications-engineering-symbolic": ["system-run-symbolic", "emblem-system-symbolic"],
        "applications-games-symbolic": ["emoji-activities-symbolic"],
        "applications-graphics-symbolic": ["color-select-symbolic", "emoji-objects-symbolic"],
        "applications-multimedia-symbolic": ["media-playback-start-symbolic", "folder-videos-symbolic"],
        "applications-office-symbolic": ["x-office-document-symbolic", "folder-documents-symbolic", "text-x-generic-symbolic"],
        "applications-science-symbolic": ["emoji-objects-symbolic", "system-run-symbolic"],
        "audio-headphones-symbolic": ["audio-volume-high-symbolic", "folder-music-symbolic"],
        "audio-input-microphone-symbolic": ["media-record-symbolic", "audio-volume-high-symbolic"],
        "audio-speakers-symbolic": ["audio-volume-high-symbolic"],
        "audio-x-generic-symbolic": ["folder-music-symbolic", "audio-volume-high-symbolic"],
        "auth-fingerprint-symbolic": ["dialog-password-symbolic", "changes-prevent-symbolic"],
        "bank-symbolic": ["emoji-objects-symbolic"],
        "battery-caution-symbolic": ["dialog-warning-symbolic"],
        "battery-empty-symbolic": ["dialog-warning-symbolic"],
        "battery-full-charging-symbolic": ["display-brightness-symbolic", "emblem-important-symbolic"],
        "battery-full-symbolic": ["object-select-symbolic", "display-brightness-symbolic"],
        "battery-good-symbolic": ["object-select-symbolic", "display-brightness-symbolic"],
        "battery-low-symbolic": ["dialog-warning-symbolic"],
        "bicycle-symbolic": ["emoji-travel-symbolic"],
        "bus-symbolic": ["emoji-travel-symbolic"],
        "cafe-symbolic": ["emoji-food-symbolic"],
        "cake-symbolic": ["emoji-food-symbolic"],
        "call-start-symbolic": ["media-playback-start-symbolic", "avatar-default-symbolic"],
        "call-stop-symbolic": ["media-playback-stop-symbolic", "window-close-symbolic"],
        "camera-disabled-symbolic": ["view-conceal-symbolic", "insert-image-symbolic"],
        "camera-photo-symbolic": ["insert-image-symbolic", "folder-pictures-symbolic"],
        "camera-video-symbolic": ["folder-videos-symbolic", "insert-image-symbolic"],
        "car-symbolic": ["emoji-travel-symbolic"],
        "chat-message-new-symbolic": ["adw-mail-send-symbolic", "face-smile-symbolic"],
        "chat-symbolic": ["user-available-symbolic", "face-smile-symbolic"],
        "checkbox-checked-symbolic": ["object-select-symbolic", "switch-on-symbolic"],
        "checkbox-symbolic": ["switch-off-symbolic"],
        "computer-symbolic": ["user-desktop-symbolic"],
        "contact-new-symbolic": ["avatar-default-symbolic", "list-add-symbolic"],
        "credit-card-symbolic": ["emoji-objects-symbolic"],
        "document-edit-symbolic": ["document-open-symbolic", "text-x-generic-symbolic"],
        "document-new-symbolic": ["list-add-symbolic", "text-x-generic-symbolic"],
        "document-send-symbolic": ["adw-mail-send-symbolic", "go-next-symbolic"],
        "drive-removable-media-symbolic": ["drive-harddisk-symbolic"],
        "edit-redo-symbolic": ["go-next-symbolic", "view-refresh-symbolic"],
        "edit-undo-symbolic": ["go-previous-symbolic", "view-refresh-symbolic"],
        "emblem-default-symbolic": ["object-select-symbolic"],
        "emblem-favorite-symbolic": ["starred-symbolic", "bookmark-new-symbolic"],
        "emblem-money-symbolic": ["emoji-objects-symbolic"],
        "emblem-ok-symbolic": ["object-select-symbolic"],
        "emblem-synchronizing-symbolic": ["view-refresh-symbolic"],
        "emblem-system-symbolic": ["preferences-system-symbolic", "applications-system-symbolic"],
        "ferry-symbolic": ["emoji-travel-symbolic"],
        "flag-symbolic": ["emoji-flags-symbolic"],
        "format-indent-less-symbolic": ["pan-start-symbolic", "view-list-symbolic"],
        "format-indent-more-symbolic": ["pan-end-symbolic", "view-list-symbolic"],
        "format-justify-center-symbolic": ["view-list-symbolic"],
        "format-justify-fill-symbolic": ["view-list-symbolic"],
        "format-justify-left-symbolic": ["view-list-symbolic"],
        "format-justify-right-symbolic": ["view-list-symbolic"],
        "format-text-bold-symbolic": ["text-x-generic-symbolic"],
        "format-text-italic-symbolic": ["text-x-generic-symbolic"],
        "format-text-strikethrough-symbolic": ["text-x-generic-symbolic"],
        "format-text-symbolic": ["format-text-bold-symbolic", "text-x-generic-symbolic"],
        "format-text-underline-symbolic": ["text-x-generic-symbolic"],
        "gas-station-symbolic": ["emoji-travel-symbolic"],
        "go-bottom-symbolic": ["pan-down-symbolic"],
        "go-down-symbolic": ["pan-down-symbolic"],
        "go-first-symbolic": ["go-previous-symbolic", "pan-start-symbolic"],
        "go-home-symbolic": ["user-home-symbolic"],
        "go-jump-symbolic": ["adw-external-link-symbolic", "go-next-symbolic"],
        "go-last-symbolic": ["go-next-symbolic", "pan-end-symbolic"],
        "go-top-symbolic": ["pan-up-symbolic"],
        "go-up-symbolic": ["pan-up-symbolic"],
        "heart-symbolic": ["starred-symbolic", "bookmark-new-symbolic"],
        "help-about-symbolic": ["dialog-information-symbolic"],
        "image-missing-symbolic": ["dialog-information-symbolic"],
        "image-x-generic-symbolic": ["insert-image-symbolic", "folder-pictures-symbolic"],
        "input-gaming-symbolic": ["emoji-activities-symbolic"],
        "input-keyboard-symbolic": ["caps-lock-symbolic", "emoji-symbols-symbolic"],
        "input-mouse-symbolic": ["emoji-objects-symbolic"],
        "input-touchpad-symbolic": ["gesture-swipe-right-symbolic", "emoji-objects-symbolic"],
        "insert-link-symbolic": ["adw-external-link-symbolic", "insert-object-symbolic"],
        "insert-text-symbolic": ["text-x-generic-symbolic", "insert-object-symbolic"],
        "internet-news-reader-symbolic": ["x-office-document-symbolic", "folder-documents-symbolic", "text-x-generic-symbolic"],
        "location-services-disabled-symbolic": ["find-location-symbolic", "view-conceal-symbolic"],
        "mail-attachment-symbolic": ["insert-object-symbolic", "document-open-symbolic"],
        "mail-forward-symbolic": ["adw-mail-send-symbolic", "go-next-symbolic"],
        "mail-inbox-symbolic": ["mail-unread-symbolic", "folder-download-symbolic", "adw-mail-send-symbolic"],
        "mail-mark-important-symbolic": ["emblem-important-symbolic", "adw-mail-send-symbolic"],
        "mail-message-new-symbolic": ["adw-mail-send-symbolic"],
        "mail-outbox-symbolic": ["mail-send-symbolic", "adw-mail-send-symbolic"],
        "mail-read-symbolic": ["adw-mail-send-symbolic", "text-x-generic-symbolic"],
        "mail-reply-sender-symbolic": ["go-previous-symbolic", "adw-mail-send-symbolic"],
        "mail-send-symbolic": ["adw-mail-send-symbolic"],
        "mail-unread-symbolic": ["adw-mail-send-symbolic"],
        "map-symbolic": ["mark-location-symbolic", "find-location-symbolic"],
        "mark-location-symbolic": ["find-location-symbolic"],
        "media-optical-symbolic": ["drive-harddisk-symbolic", "media-eject-symbolic"],
        "media-playlist-repeat-song-symbolic": ["media-playlist-repeat-symbolic"],
        "media-playlist-shuffle-symbolic": ["media-playlist-repeat-symbolic", "view-refresh-symbolic"],
        "media-seek-backward-symbolic": ["go-previous-symbolic"],
        "media-seek-forward-symbolic": ["go-next-symbolic"],
        "media-skip-backward-symbolic": ["go-previous-symbolic"],
        "media-skip-forward-symbolic": ["go-next-symbolic"],
        "media-view-subtitles-symbolic": ["text-x-generic-symbolic"],
        "microphone-disabled-symbolic": ["audio-volume-muted-symbolic"],
        "network-cellular-signal-excellent-symbolic": ["network-workgroup-symbolic", "network-server-symbolic"],
        "network-cellular-symbolic": ["network-workgroup-symbolic", "network-server-symbolic"],
        "network-offline-symbolic": ["dialog-warning-symbolic", "network-workgroup-symbolic"],
        "network-receive-symbolic": ["folder-download-symbolic", "pan-down-symbolic"],
        "network-transmit-symbolic": ["adw-mail-send-symbolic", "pan-up-symbolic"],
        "network-wired-symbolic": ["network-server-symbolic", "network-workgroup-symbolic"],
        "network-wireless-acquiring-symbolic": ["process-working-symbolic", "network-workgroup-symbolic"],
        "network-wireless-offline-symbolic": ["dialog-warning-symbolic", "network-workgroup-symbolic"],
        "network-wireless-symbolic": ["network-workgroup-symbolic", "network-server-symbolic"],
        "night-light-symbolic": ["display-brightness-symbolic"],
        "non-starred-symbolic": ["bookmark-new-symbolic"],
        "notifications-disabled-symbolic": ["audio-volume-muted-symbolic", "emblem-important-symbolic"],
        "object-flip-horizontal-symbolic": ["view-refresh-symbolic", "orientation-landscape-symbolic"],
        "object-rotate-left-symbolic": ["gesture-rotate-anticlockwise-symbolic", "view-refresh-symbolic"],
        "object-rotate-right-symbolic": ["gesture-rotate-clockwise-symbolic", "view-refresh-symbolic"],
        "orientation-portrait-left-symbolic": ["orientation-portrait-symbolic"],
        "package-x-generic-symbolic": ["insert-object-symbolic", "folder-symbolic"],
        "phone-symbolic": ["orientation-portrait-symbolic", "emoji-objects-symbolic"],
        "power-profile-performance-symbolic": ["display-brightness-symbolic", "system-run-symbolic"],
        "preferences-desktop-accessibility-symbolic": ["emoji-body-symbolic", "emblem-system-symbolic"],
        "preferences-desktop-locale-symbolic": ["emoji-flags-symbolic", "network-workgroup-symbolic"],
        "preferences-other-symbolic": ["emblem-system-symbolic"],
        "preferences-system-network-symbolic": ["network-workgroup-symbolic", "emblem-system-symbolic"],
        "preferences-system-notifications-symbolic": ["emblem-important-symbolic", "emblem-system-symbolic"],
        "preferences-system-symbolic": ["emblem-system-symbolic"],
        "preferences-system-time-symbolic": ["emoji-recent-symbolic", "document-open-recent-symbolic"],
        "process-stop-symbolic": ["window-close-symbolic", "media-playback-stop-symbolic"],
        "qr-code-symbolic": ["view-grid-symbolic"],
        "radio-checked-symbolic": ["object-select-symbolic", "switch-on-symbolic"],
        "radio-symbolic": ["switch-off-symbolic"],
        "restaurant-symbolic": ["emoji-food-symbolic"],
        "scanner-symbolic": ["printer-symbolic", "document-open-symbolic"],
        "security-high-symbolic": ["changes-prevent-symbolic", "dialog-password-symbolic"],
        "security-low-symbolic": ["dialog-warning-symbolic", "changes-allow-symbolic"],
        "semi-starred-symbolic": ["bookmark-new-symbolic"],
        "send-to-symbolic": ["adw-mail-send-symbolic", "adw-external-link-symbolic"],
        "sensors-temperature-symbolic": ["weather-clear-symbolic", "display-brightness-symbolic"],
        "shopping-bag-symbolic": ["package-x-generic-symbolic", "insert-object-symbolic"],
        "shopping-cart-symbolic": ["package-x-generic-symbolic", "insert-object-symbolic"],
        "sidebar-show-right-symbolic": ["open-menu-symbolic", "view-list-symbolic"],
        "sidebar-show-symbolic": ["open-menu-symbolic", "view-list-symbolic"],
        "starred-symbolic": ["bookmark-new-symbolic", "emoji-symbols-symbolic"],
        "system-log-in-symbolic": ["go-next-symbolic"],
        "system-log-out-symbolic": ["go-previous-symbolic", "window-close-symbolic"],
        "system-shutdown-symbolic": ["window-close-symbolic"],
        "system-users-symbolic": ["avatar-default-symbolic", "emoji-people-symbolic"],
        "tablet-symbolic": ["orientation-landscape-symbolic", "user-desktop-symbolic"],
        "tag-symbolic": ["user-bookmarks-symbolic", "bookmark-new-symbolic"],
        "text-x-script-symbolic": ["text-x-generic-symbolic"],
        "thunderbolt-symbolic": ["display-brightness-symbolic", "system-run-symbolic"],
        "timer-symbolic": ["alarm-symbolic", "emoji-recent-symbolic", "document-open-recent-symbolic"],
        "train-symbolic": ["emoji-travel-symbolic"],
        "user-bookmarks-symbolic": ["bookmark-new-symbolic"],
        "utilities-system-monitor-symbolic": ["applications-utilities-symbolic", "function-linear-symbolic", "system-run-symbolic"],
        "utilities-terminal-symbolic": ["application-x-executable-symbolic", "system-run-symbolic"],
        "video-display-symbolic": ["user-desktop-symbolic"],
        "video-x-generic-symbolic": ["folder-videos-symbolic", "media-playback-start-symbolic"],
        "view-app-grid-symbolic": ["view-grid-symbolic"],
        "view-column-symbolic": ["view-dual-symbolic", "view-grid-symbolic"],
        "view-dual-symbolic": ["view-grid-symbolic"],
        "view-filter-symbolic": ["system-search-symbolic"],
        "view-fullscreen-symbolic": ["window-maximize-symbolic"],
        "view-list-bullet-symbolic": ["view-list-symbolic"],
        "view-list-ordered-symbolic": ["view-list-symbolic"],
        "view-more-horizontal-symbolic": ["view-more-symbolic", "open-menu-symbolic"],
        "view-paged-symbolic": ["folder-documents-symbolic", "view-grid-symbolic"],
        "view-pin-symbolic": ["bookmark-new-symbolic", "adw-tab-unpin-symbolic"],
        "view-restore-symbolic": ["window-restore-symbolic"],
        "view-sort-ascending-symbolic": ["pan-up-symbolic", "view-list-symbolic"],
        "weather-clear-night-symbolic": ["display-brightness-symbolic", "emoji-nature-symbolic"],
        "weather-clear-symbolic": ["display-brightness-symbolic", "emoji-nature-symbolic"],
        "weather-few-clouds-night-symbolic": ["emoji-nature-symbolic", "display-brightness-symbolic"],
        "weather-few-clouds-symbolic": ["emoji-nature-symbolic", "display-brightness-symbolic"],
        "weather-fog-symbolic": ["emoji-nature-symbolic"],
        "weather-overcast-symbolic": ["emoji-nature-symbolic"],
        "weather-severe-alert-symbolic": ["dialog-warning-symbolic"],
        "weather-showers-scattered-symbolic": ["emoji-nature-symbolic"],
        "weather-showers-symbolic": ["emoji-nature-symbolic"],
        "weather-snow-symbolic": ["emoji-nature-symbolic"],
        "weather-storm-symbolic": ["dialog-warning-symbolic", "emoji-nature-symbolic"],
        "weather-windy-symbolic": ["emoji-nature-symbolic"],
        "web-browser-symbolic": ["adw-external-link-symbolic", "network-workgroup-symbolic"],
        "window-new-symbolic": ["adw-external-link-symbolic", "window-maximize-symbolic"],
        "x-office-address-book-symbolic": ["avatar-default-symbolic", "folder-documents-symbolic"],
        "x-office-calendar-symbolic": ["emoji-recent-symbolic", "document-open-recent-symbolic"],
        "x-office-document-symbolic": ["folder-documents-symbolic", "text-x-generic-symbolic"],
        "x-office-spreadsheet-symbolic": ["view-grid-symbolic", "text-x-generic-symbolic"],
        "zoom-fit-best-symbolic": ["window-maximize-symbolic"],
        "zoom-in-symbolic": ["value-increase-symbolic", "list-add-symbolic"],
        "zoom-out-symbolic": ["value-decrease-symbolic", "list-remove-symbolic"],
    ]

    /// Returns true if the active GTK4 `GtkIconTheme` contains `iconName`.
    internal static func hasThemeIcon(_ iconName: String) -> Bool {
        #if os(Linux) && canImport(CGTK4Adwaita)
        return tepui_icon_theme_has_icon(iconName) != 0
        #else
        return false
        #endif
    }

    /// Maps a semantic SF Symbol name to its Freedesktop / GNOME icon-theme name.
    public static func freedesktopIconName(for systemName: String) -> String {
        let raw = SemanticSymbol.lookup(systemName).freedesktopIconName
        #if os(Linux) && canImport(CGTK4Adwaita)
        if tepui_icon_theme_has_icon(raw) != 0 {
            return raw
        }
        if let fallbacks = adwaitaIconFallbacks[raw] {
            for candidate in fallbacks where tepui_icon_theme_has_icon(candidate) != 0 {
                return candidate
            }
        }
        if tepui_icon_theme_has_icon("dialog-information-symbolic") != 0 {
            return "dialog-information-symbolic"
        }
        #endif
        return raw
    }

    private static let baseAdwaitaHarmonyCSS = """
    list.tepui-list > row.tepui-list-row { padding: 8px 12px; }
    row.tepui-list-row > button.tepui-link { font-weight: inherit; min-height: 0; margin: -8px -12px; padding: 8px 12px; }
    list > row.tepui-list-row.tepui-no-separator { border-bottom-color: transparent; }
    list.tepui-list > row.tepui-list-row.tepui-lazy-rows { padding: 0; min-height: 0; border: none; }
    .tepui-group-box { padding: 12px; }
    scale.tepui-no-thumb slider { opacity: 0; }
    .tepui-fixed-tab button { opacity: 0; }
    entry.tepui-capsule-field { border-radius: 9999px; padding-left: 14px; padding-right: 14px; }
    entry.flat, entry.flat:focus-within { background: none; box-shadow: none; outline-color: transparent; }
    .tepui-focusable:focus:focus-visible { outline: 2px solid alpha(@accent_color, 0.5); outline-offset: 1px; border-radius: 6px; }
    .tepui-no-focus-effect:focus-visible, .tepui-no-focus-effect *:focus-visible,
    .tepui-no-focus-effect:focus-within, .tepui-no-focus-effect *:focus-within { outline-color: transparent; }
    .tepui-tab-badge { border-radius: 9999px; padding: 1px 7px; background-color: alpha(@window_fg_color, 0.14); }
    scrolledwindow.tepui-no-bars > scrollbar { opacity: 0; }
    .tepui-alternating row.tepui-list-row:nth-child(even):not(:selected) { background-color: alpha(@window_fg_color, 0.05); }
    .tepui-table-row { padding: 6px 12px; border-radius: 6px; }
    .tepui-table-row.tepui-alternate { background-color: alpha(@window_fg_color, 0.05); }
    .tepui-bordered { border: 1px solid alpha(@window_fg_color, 0.15); border-radius: 6px; }
    .tepui-table-row.accent { background-color: alpha(@accent_bg_color, 0.14); }
    .tepui-text-editor { border-radius: 8px; }
    button.tepui-size-mini { padding: 0 6px; min-height: 20px; font-size: 85%; }
    button.tepui-size-small { padding: 2px 8px; min-height: 22px; }
    button.tepui-size-large { padding: 8px 20px; min-height: 28px; }
    button.tepui-size-extraLarge { padding: 12px 28px; min-height: 32px; }
    button.tepui-btn-plain { padding: 0; min-width: 0; min-height: 0; }
    popover.background > contents, popover.tepui-menu-popover > contents { box-shadow: none; margin: 0; border: 1px solid alpha(currentColor, 0.18); border-radius: 10px; }
    popover.background > arrow { box-shadow: none; }
    popover.tepui-menu-popover > contents { padding: 6px; }
    popover.tepui-menu-popover button { background: transparent; border: none; box-shadow: none; padding: 6px 10px; min-height: 30px; border-radius: 6px; font-weight: normal; }
    popover.tepui-menu-popover button:hover { background-color: alpha(currentColor, 0.08); }
    popover.tepui-menu-popover button:active { background-color: alpha(currentColor, 0.14); }
    """

    /// Generates window-level GTK4 CSS scaling relative typography for text zoom (`Ctrl +`/`-`/`0`).
    public static func textZoomCSS(scale: Double) -> String {
        guard abs(scale - 1.0) > 0.001 else { return "" }
        let percent = Int((scale * 100.0).rounded())
        return "window, dialog, popover { font-size: \(percent)%; }"
    }

    /// Maps a continuous desktop text zoom multiplier (`0.7...2.0`) onto SwiftUI's `DynamicTypeSize`.
    public static func dynamicTypeSize(forZoomScale scale: Double) -> DynamicTypeSize {
        switch scale {
        case ..<0.75: return .xSmall
        case ..<0.85: return .small
        case ..<0.95: return .medium
        case ..<1.05: return .large
        case ..<1.15: return .xLarge
        case ..<1.25: return .xxLarge
        case ..<1.35: return .xxxLarge
        case ..<1.55: return .accessibility1
        case ..<1.75: return .accessibility2
        case ..<1.95: return .accessibility3
        default: return .accessibility4
        }
    }

    /// Generates GTK4 / libadwaita accent CSS overrides from an Xcode `AccentColor.colorset`.
    public static func accentColorCSS(for accent: TepAssetCatalog.AdaptiveColorSet, isDark: Bool) -> String {
        func linearize(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        func relativeLuminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
            0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
        }
        let base = isDark ? accent.dark : accent.light
        let lum = relativeLuminance(base.red, base.green, base.blue)
        func hex(_ lighter: Double) -> String {
            let parts = [base.red, base.green, base.blue].map { Int((($0 + (1 - $0) * lighter) * 255).rounded()) }
            return String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
        }
        // White needs a contrast of 3.
        let fgHex = lum > 0.3 ? "#1A0A14" : "#FFFFFF"
        // Text in a strong color is hard to read on a dark window; what is filled with it is as the app has it.
        return """
        @define-color accent_bg_color \(hex(0));
        @define-color accent_color \(hex(isDark && lum < 0.24 ? 0.24 : 0));
        @define-color accent_fg_color \(fgHex);
        """
    }

    private static func effectiveBaseCSS(isDark: Bool) -> String {
        if let accent = TepAssetCatalog.resolveAccentColor() {
            return accentColorCSS(for: accent, isDark: isDark) + "\n" + baseAdwaitaHarmonyCSS
        }
        return baseAdwaitaHarmonyCSS
    }

    public static let minTextZoomScale: Double = 0.7
    public static let maxTextZoomScale: Double = 2.0
    public static let textZoomStep: Double = 0.1

    public private(set) var textZoomScale: Double = 1.0
    public var onTextZoomChanged: (@MainActor (Double, DynamicTypeSize) -> Void)?

    public func setTextZoomScale(_ scale: Double) {
        let clamped = min(Self.maxTextZoomScale, max(Self.minTextZoomScale, scale))
        let quantized = (clamped * 10.0).rounded() / 10.0
        guard abs(quantized - textZoomScale) > 0.001 else { return }
        textZoomScale = quantized
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive {
            for (handle, desc) in liveWidgets {
                if let font = desc.properties.font, font.style == nil,
                   let ptr = nativePointers[handle] {
                    let cssClass = GTK4StyleRenderer.cssClass(for: handle, inWindow: windowNumber)
                    let cssRules = GTK4StyleRenderer.cssRules(
                        for: desc.properties,
                        handle: handle,
                        inWindow: windowNumber,
                        kind: desc.kind,
                        textZoomScale: textZoomScale
                    )
                    updateWidgetSharedCSS(ptr: ptr, handle: handle, cssClass: cssClass, cssRules: cssRules)
                }
            }
            markSharedCSSDirty()
        }
        #endif
        onTextZoomChanged?(textZoomScale, Self.dynamicTypeSize(forZoomScale: textZoomScale))
    }

    public func zoomIn() {
        setTextZoomScale(textZoomScale + Self.textZoomStep)
    }

    public func zoomOut() {
        setTextZoomScale(textZoomScale - Self.textZoomStep)
    }

    public func resetZoom() {
        setTextZoomScale(1.0)
    }

    /// Handles standard desktop text-zoom shortcuts (`Ctrl +`/`=`, `Ctrl -`, `Ctrl 0`, plus keypad variants).
    @discardableResult
    public func handleWindowZoomKeyPress(keyval: UInt32, state: UInt32) -> Bool {
        let ctrlPressed = (state & 0x4) != 0
        let altPressed = (state & 0x8) != 0
        guard ctrlPressed && !altPressed else { return false }
        // The app's own shortcuts come first, such as those that zoom its drawing.
        func isTaken(_ keys: Set<String>) -> Bool {
            liveWidgets.values.contains {
                guard let shortcut = $0.properties.keyboardShortcut, keys.contains(shortcut.key) else { return false }
                return !shortcut.modifiers.isDisjoint(with: [.command, .control]) && !shortcut.modifiers.contains(.option)
            }
        }
        switch keyval {
        case 0x002b, 0x003d, 0xffab: // +, =, KP_Add
            if isTaken(["+", "="]) { return false }
            zoomIn()
            return true
        case 0x002d, 0x005f, 0xffad: // -, _, KP_Subtract
            if isTaken(["-", "_"]) { return false }
            zoomOut()
            return true
        case 0x0030, 0xffb0: // 0, KP_0
            if isTaken(["0"]) { return false }
            resetZoom()
            return true
        default:
            return false
        }
    }

    private var nextID: UInt64 = 1
    private(set) var liveWidgets: [WidgetHandle: WidgetDescriptor] = [:]
    private var childMap: [WidgetHandle: [WidgetHandle]] = [:]
    private var parentMap: [WidgetHandle: WidgetHandle] = [:]
    /// The class a stack's header bar or a sheet has from a view inside it.
    private var surfaceClasses: [WidgetHandle: String] = [:]
    /// Where stacks and grids put their children, as `tepui_widget_set_align` takes it; -1 along the stack.
    private var stackPlaces: [WidgetHandle: (horizontal: Int32, vertical: Int32)] = [:]
    /// Views that get all the height of the group they are in, to be placed in it.
    private var placedInHeight: Set<WidgetHandle> = []
    private var rootHandle: WidgetHandle?

    private var actions: [WidgetHandle: @MainActor () -> Void] = [:]
    private var boolHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var sliderTicks: [WidgetHandle: [SliderDetails.Tick]] = [:]
    private var textHandlers: [WidgetHandle: @MainActor (String) -> Void] = [:]
    private var doubleHandlers: [WidgetHandle: @MainActor (Double) -> Void] = [:]
    private var selectionHandlers: [WidgetHandle: @MainActor (Int) -> Void] = [:]
    private var focusHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var longPressHandlers: [WidgetHandle: @MainActor () -> Void] = [:]
    private var accessibilityHandlers: [WidgetHandle: @MainActor (Int, Bool) -> Void] = [:]
    /// The names that GTK has for each widget's actions.
    private var accessibilityActionNames: [WidgetHandle: [String]] = [:]
    private var textSelectionHandlers: [WidgetHandle: @MainActor (Range<Int>) -> Void] = [:]
    private var toldSelections: [WidgetHandle: UInt64] = [:]
    private var keyPressHandlers: [WidgetHandle: @MainActor (KeyPressEvent) -> KeyPressResult] = [:]
    private var gestureHandlers: [WidgetHandle: @MainActor (GestureEvent) -> Void] = [:]
    private var dropHandlers: [WidgetHandle: @MainActor ([String]) -> Bool] = [:]
    private var hoverHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var geometryHandlers: [WidgetHandle: @MainActor (CGSize) -> Void] = [:]
    private var positionHandlers: [WidgetHandle: @MainActor (CGPoint) -> Void] = [:]
    private var rowsNeededHandlers: [WidgetHandle: @MainActor (Range<Int>) -> Void] = [:]

    /// Suppresses GTK signal re-entrancy while programmatically mutating widget properties.
    private var isApplyingProperties: Bool = false
    /// Active `withAnimation` batch animation name during a reconciler flush.
    private var activeBatchAnimationName: String?
    /// Those with a direction of their own.
    private var directedWidgets: Set<WidgetHandle> = []
    private var tableFocusedRow: [WidgetHandle: Int] = [:]

    #if os(Linux) && canImport(CGTK4Adwaita)
    var nativePointers: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    /// Children of custom layouts placed past the left or top edge.
    private var slotsOutsideLayout: Set<WidgetHandle> = []
    private var callbackContexts: [WidgetHandle: GTKCallbackContext] = [:]
    private var clickSignalIDs: [WidgetHandle: gulong] = [:]
    private var boolSignalIDs: [WidgetHandle: gulong] = [:]
    private var textSignalIDs: [WidgetHandle: gulong] = [:]
    private var doubleSignalIDs: [WidgetHandle: gulong] = [:]
    private var selectionSignalIDs: [WidgetHandle: gulong] = [:]
    private var geometryTickIDs: [WidgetHandle: guint] = [:]
    private var lazyGroups: [UInt64: LazyGroup] = [:]
    private var tableBodies: [WidgetHandle: TableBody] = [:]
    private var appliedFocus: [WidgetHandle: Bool] = [:]
    private var appliedPointers: [WidgetHandle: String] = [:]
    private var shownBarFlashes: [WidgetHandle: Int] = [:]
    private var positionTickIDs: [WidgetHandle: guint] = [:]
    private var lastDropdownOptions: [WidgetHandle: [String]] = [:]
    private var pickerKinds: [WidgetHandle: String] = [:]
    private var pickerLabels: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var pickerControls: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var textEditorViews: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    /// Those whose text has styles.
    private var styledEditors: Set<WidgetHandle> = []
    private var toggleSwitches: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toggleLabels: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var stepperSpins: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var stepperLabels: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var colorPickerLabels: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var colorPickerButtons: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var syncingColorPickerHandles: Set<WidgetHandle> = []
    private var tabSwitcherBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var tabContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var commandMenuBarBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var commandMenuContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var tableHeaderBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var tableColumnMenuButtons: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var tableColumnSizeGroups: [WidgetHandle: [UnsafeMutableRawPointer]] = [:]
    private var tableRowTrailingSpacers: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var searchBarEntries: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var windowTabStrips: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var searchBarContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarTopBars: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarWindowTitles: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarLeadingBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarPrincipalBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarTrailingBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarBottomBars: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    /// When a `.toolbar` is hoisted into an ancestor `NavigationStack` or `NavigationSplitView` pane headerbar.
    private var hoistedToolbarHost: [WidgetHandle: WidgetHandle] = [:]
    private var navStackHeaderBars: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    /// The window title and the menus that it opens.
    private var navStackTitleBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var toolbarTitleMenuBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var navStackWindowTitles: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var navStackBackButtons: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var navStackContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var navStackBackSignalIDs: [WidgetHandle: gulong] = [:]
    private var navStackHoistedToolbars: [WidgetHandle: Set<WidgetHandle>] = [:]
    private var splitPaneNestedNavHandled: [WidgetHandle: (sidebar: Bool, detail: Bool)] = [:]
    private var splitViewHoistedToolbars: [WidgetHandle: (sidebar: Set<WidgetHandle>, detail: Set<WidgetHandle>)] = [:]
    nonisolated(unsafe) private var sharedCSSProvider: UnsafeMutablePointer<GtkCssProvider>?
    private var widgetCSSRules: [WidgetHandle: String] = [:]
    private var appliedAdwaitaClasses: [WidgetHandle: Set<String>] = [:]
    private var isInFlushBatch: Bool = false
    private var frames: UnsafeMutablePointer<tepui_frames>?
    private var showFrame: (@MainActor () -> Void)?
    private var scrolledToPlace: Set<WidgetHandle> = []
    private var sharedCSSDirty: Bool = false
    /// Enabled by `GTK4AppHost` so top-level `NavigationStack` / `NavigationSplitView` enable native CSD title buttons.
    var managesWindowChrome: Bool = false
    private var lastRootHadNavigationChrome: Bool? = nil
    private var presentedDialogs: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var presentedDialogClosedSignals: [WidgetHandle: gulong] = [:]
    private var presentedAlertResponseSignals: [WidgetHandle: gulong] = [:]
    private var presentedAlertButtonMap: [WidgetHandle: [String: WidgetHandle]] = [:]
    private var presentedAlertOrderedLabels: [WidgetHandle: [(id: String, label: String)]] = [:]
    private var presentedPopovers: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var presentedPopoverClosedSignals: [WidgetHandle: gulong] = [:]
    private var programmaticallyClosingPresentations: Set<WidgetHandle> = []
    var onRootChanged: ((UnsafeMutablePointer<GtkWidget>?) -> Void)?
    #endif

    private static var windowCount = 0
    private let windowNumber: Int

    public init(enableLiveDisplay: Bool = true) {
        windowNumber = Self.windowCount
        Self.windowCount += 1
        #if os(Linux) && canImport(CGTK4Adwaita)
        if enableLiveDisplay {
            self.isLiveDisplayActive = tepui_gtk_init_headless_safe() != 0
            if self.isLiveDisplayActive {
                // By the language the app is shown in, which need not be the desktop's.
                let isRightToLeft = EnvironmentValues().layoutDirection == .rightToLeft
                gtk_widget_set_default_direction(isRightToLeft ? GTK_TEXT_DIR_RTL : GTK_TEXT_DIR_LTR)
                _ViewPictures.draw = { Self.picture(of: $0, proposedSize: $1, scale: $2) }
                _WindowDragging.begin = { tepui_request_window_move() }
                GTK4StyleRenderer.drawsInSpace = tepui_draws_in_space() != 0
                self.sharedCSSProvider = tepui_shared_css_provider_new()
                if let provider = self.sharedCSSProvider {
                    let isDark = tepui_is_dark_mode() != 0
                    Self.effectiveBaseCSS(isDark: isDark).withCString { tepui_shared_css_provider_update(provider, $0) }
                }
            }
        }
        #else
        _ = enableLiveDisplay
        #endif
    }

    deinit {
        #if os(Linux) && canImport(CGTK4Adwaita)
        if let provider = sharedCSSProvider {
            tepui_shared_css_provider_destroy(provider)
        }
        #endif
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    /// Draws a view off screen, with a backend of its own.
    private static func picture(of view: AnyView, proposedSize: ProposedViewSize, scale: Double) -> _ViewPicture? {
        let drewInSpace = GTK4StyleRenderer.drawsInSpace
        GTK4StyleRenderer.drawsInSpace = false
        defer { GTK4StyleRenderer.drawsInSpace = drewInSpace }
        let backend = GTK4AdwaitaBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        reconciler.flushIfNeeded()
        guard let root = backend.currentRoot, let content = backend.nativePointers[root] else { return nil }

        var isOwnWindow: gboolean = 0
        guard let window = tepui_picture_attach(content, &isOwnWindow) else { return nil }
        defer { tepui_picture_detach(content, window, isOwnWindow) }
        var width: Int32 = 0, height: Int32 = 0
        // Views that depend on their size are built again with it.
        for _ in 0..<4 {
            tepui_picture_lay_out(
                content, Double(proposedSize.width ?? -1), Double(proposedSize.height ?? -1),
                backend.expandsHorizontally(root) ? 1 : 0, backend.expandsVertically(root) ? 1 : 0, &width, &height
            )
            reconciler.flushIfNeeded()
        }
        // Whole pixels, and no more memory than a display would need many times over.
        let pixelWidth = (Double(width) * scale).rounded(.up), pixelHeight = (Double(height) * scale).rounded(.up)
        guard width > 0, height > 0, pixelWidth <= 32767, pixelHeight <= 32767, pixelWidth * pixelHeight <= 268_435_456 else { return nil }
        var rgba = Data(count: Int(pixelWidth) * Int(pixelHeight) * 4)
        let isDrawn = rgba.withUnsafeMutableBytes { buffer in
            tepui_picture_draw(
                content, window, scale, Int32(pixelWidth), Int32(pixelHeight), buffer.bindMemory(to: UInt8.self).baseAddress
            ) != 0
        }
        return isDrawn ? _ViewPicture(rgba: rgba, width: Int(pixelWidth), height: Int(pixelHeight)) : nil
    }
    #endif

    public func createWidget(_ descriptor: WidgetDescriptor) -> WidgetHandle {
        let descriptor = descriptor.hidingLabel
        let handle = WidgetHandle(rawValue: nextID)
        nextID += 1
        liveWidgets[handle] = descriptor
        childMap[handle] = []

        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive, let ptr = allocateNativeWidget(for: descriptor) {
            nativePointers[handle] = tepui_ref_sink_widget(ptr)
            callbackContexts[handle] = GTKCallbackContext(handle: handle, backend: self)
            applyNativeProperties(descriptor, handle: handle, to: ptr)
        }
        #endif

        return handle
    }

    public func updateWidget(_ handle: WidgetHandle, descriptor: WidgetDescriptor) {
        let descriptor = descriptor.hidingLabel
        let oldNavTitle = liveWidgets[handle]?.properties.navigationTitle
        let hidBackButton = liveWidgets[handle]?.properties.hidesBackButton
        let oldAlignment = liveWidgets[handle]?.properties.titleAlignment
        let oldSubtitle = liveWidgets[handle]?.properties.navigationSubtitle, oldBar = liveWidgets[handle]?.properties.barBackground
        let oldOpacityHidden = (liveWidgets[handle]?.properties.opacity ?? 1.0) <= 0.001
        let wasSelectedRow = liveWidgets[handle]?.properties.listRowIsSelected
        let hadSelectedIndices = liveWidgets[handle]?.properties.selectedIndices
        let oldHidesToolbar = liveWidgets[handle]?.properties.hidesWindowToolbar == true
        let oldFrame = liveWidgets[handle]?.properties.frame
        liveWidgets[handle] = descriptor
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive, let ptr = nativePointers[handle] {
            applyNativeProperties(descriptor, handle: handle, to: ptr)
            if descriptor.properties.frame != oldFrame { placeInScroll(around: handle) }
            if descriptor.kind == .button {
                for (alert, buttons) in presentedAlertButtonMap where buttons["btn-\(handle.rawValue)"] != nil {
                    tepui_adw_alert_dialog_set_response_enabled(
                        presentedDialogs[alert], "btn-\(handle.rawValue)", descriptor.properties.isDisabled == true ? 0 : 1)
                }
            }
            if descriptor.properties.listRowIsSelected != wasSelectedRow, let list = parentMap[handle] { showListSelection(of: list) }
            if descriptor.properties.selectedIndices != hadSelectedIndices { showListSelection(of: handle) }
            if let span = descriptor.properties.lazyRows { updatePlaceholderHeight(handle, span) }
            if descriptor.kind == .sheet || descriptor.kind == .popover ||
                descriptor.kind == .alert || descriptor.kind == .confirmationDialog {
                syncPresentation(for: handle)
            } else if descriptor.kind == .table {
                layoutTable(parent: handle, parentPtr: ptr, descriptor: descriptor, rowHandles: childMap[handle] ?? [], hasNewRows: false)
            }
            let nowOpacityHidden = (descriptor.properties.opacity ?? 1.0) <= 0.001
            if descriptor.properties.navigationTitle != oldNavTitle || descriptor.properties.navigationSubtitle != oldSubtitle
                || descriptor.properties.barBackground != oldBar || descriptor.properties.titleAlignment != oldAlignment || descriptor.properties.hidesBackButton != hidBackButton
                || oldOpacityHidden != nowOpacityHidden {
                refreshAncestorNavigationChrome(from: handle)
            }
            let nowHidesToolbar = descriptor.properties.hidesWindowToolbar == true
            if oldHidesToolbar != nowHidesToolbar, managesWindowChrome, let root = rootHandle {
                let nowHasChrome = rootContainsNavigationChrome() || rootHidesWindowToolbar()
                if lastRootHadNavigationChrome != nowHasChrome {
                    lastRootHadNavigationChrome = nowHasChrome
                    onRootChanged?(nativePointers[root])
                }
            }
        }
        #endif
    }

    public func destroyWidget(_ handle: WidgetHandle) {
        #if os(Linux) && canImport(CGTK4Adwaita)
        // GTK would give its focus to the next widget that takes it.
        tepui_drop_focus_within(nativePointers[handle])
        #endif
        let destroyedDescriptor = liveWidgets.removeValue(forKey: handle)
        directedWidgets.remove(handle)
        let kind = destroyedDescriptor?.kind
        let hadNavigationTitle = !(destroyedDescriptor?.properties.navigationTitle?.isEmpty ?? true)
        let formerParent = parentMap[handle]
        if let oldChildren = childMap.removeValue(forKey: handle) {
            for child in oldChildren where parentMap[child] == handle {
                parentMap.removeValue(forKey: child)
            }
        }
        parentMap.removeValue(forKey: handle)
        stackPlaces.removeValue(forKey: handle)
        placedInHeight.remove(handle)
        surfaceClasses.removeValue(forKey: handle)
        actions.removeValue(forKey: handle)
        boolHandlers.removeValue(forKey: handle)
        textHandlers.removeValue(forKey: handle)
        doubleHandlers.removeValue(forKey: handle)
        selectionHandlers.removeValue(forKey: handle)
        focusHandlers.removeValue(forKey: handle)
        longPressHandlers.removeValue(forKey: handle)
        accessibilityHandlers.removeValue(forKey: handle)
        accessibilityActionNames.removeValue(forKey: handle)
        keyPressHandlers.removeValue(forKey: handle)
        textSelectionHandlers.removeValue(forKey: handle)
        toldSelections.removeValue(forKey: handle)
        gestureHandlers.removeValue(forKey: handle)
        dropHandlers.removeValue(forKey: handle)
        hoverHandlers.removeValue(forKey: handle)
        geometryHandlers.removeValue(forKey: handle)
        positionHandlers.removeValue(forKey: handle)
        rowsNeededHandlers.removeValue(forKey: handle)
        tableFocusedRow.removeValue(forKey: handle)

        #if os(Linux) && canImport(CGTK4Adwaita)
        heightsOfGrowing[handle] = nil
        if let group = destroyedDescriptor?.properties.lazyRows?.group {
            tepui_lazy_unwatch(nativePointers[handle])
            lazyGroups[group]?.placeholders.remove(handle)
            if lazyGroups[group]?.placeholders.isEmpty == true { lazyGroups.removeValue(forKey: group) }
        }
        if let ptr = nativePointers[handle], let tickID = positionTickIDs.removeValue(forKey: handle) {
            tepui_widget_remove_geometry_observer(ptr, tickID)
        }
        if let ptr = nativePointers[handle], let tickID = geometryTickIDs.removeValue(forKey: handle) {
            tepui_widget_remove_geometry_observer(ptr, tickID)
        }
        dismissPresentedDialog(for: handle, programmatic: true)
        if let pop = presentedPopovers.removeValue(forKey: handle) {
            programmaticallyClosingPresentations.insert(handle)
            if let sig = presentedPopoverClosedSignals.removeValue(forKey: handle) {
                tepui_disconnect_handler(pop, sig)
            }
            tepui_popover_unparent(pop)
            programmaticallyClosingPresentations.remove(handle)
        }
        if let strip = windowTabStrips.removeValue(forKey: handle) {
            tepui_tabs_silence(strip)
            g_object_unref(strip)
        }
        let searchEntry = searchBarEntries.removeValue(forKey: handle)
        searchBarContentBoxes.removeValue(forKey: handle)
        let toggleSw = toggleSwitches.removeValue(forKey: handle)
        toggleLabels.removeValue(forKey: handle)
        let stepSpin = stepperSpins.removeValue(forKey: handle)
        stepperLabels.removeValue(forKey: handle)
        colorPickerLabels.removeValue(forKey: handle)
        colorPickerButtons.removeValue(forKey: handle)
        let pickerCtrl = pickerControls.removeValue(forKey: handle)
        pickerLabels.removeValue(forKey: handle)
        let editorView = textEditorViews.removeValue(forKey: handle)
        pickerKinds.removeValue(forKey: handle)
        tableColumnMenuButtons.removeValue(forKey: handle)
        if let groups = tableColumnSizeGroups.removeValue(forKey: handle) {
            for sg in groups { tepui_size_group_unref(sg) }
        }
        appliedFocus.removeValue(forKey: handle)
        appliedPointers.removeValue(forKey: handle)
        shownBarFlashes.removeValue(forKey: handle)
        if let body = tableBodies.removeValue(forKey: handle) {
            tepui_lazy_unwatch(body.rows)
            for widget in [body.above, body.below, body.scroller] { tepui_unref_widget(widget) }
        }
        if let spacer = tableRowTrailingSpacers.removeValue(forKey: handle) {
            tepui_unref_widget(spacer)
        }
        if let backBtn = navStackBackButtons.removeValue(forKey: handle),
           let backSig = navStackBackSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(backBtn, backSig)
        }
        if let wt = navStackWindowTitles.removeValue(forKey: handle) {
            tepui_unref_widget(wt)
        }
        if let box = navStackTitleBoxes.removeValue(forKey: handle) { tepui_unref_widget(box) }
        navStackHeaderBars.removeValue(forKey: handle)
        navStackContentBoxes.removeValue(forKey: handle)
        navStackHoistedToolbars.removeValue(forKey: handle)
        splitPaneNestedNavHandled.removeValue(forKey: handle)
        splitViewHoistedToolbars.removeValue(forKey: handle)
        if let host = hoistedToolbarHost.removeValue(forKey: handle) {
            navStackHoistedToolbars[host]?.remove(handle)
            splitViewHoistedToolbars[host]?.sidebar.remove(handle)
            splitViewHoistedToolbars[host]?.detail.remove(handle)
        }
        toolbarTopBars.removeValue(forKey: handle)
        if let wt = toolbarWindowTitles.removeValue(forKey: handle) { tepui_unref_widget(wt) }
        if let b = toolbarLeadingBoxes.removeValue(forKey: handle) { tepui_unref_widget(b) }
        if let b = toolbarPrincipalBoxes.removeValue(forKey: handle) { tepui_unref_widget(b) }
        if let b = toolbarTitleMenuBoxes.removeValue(forKey: handle) {
            tepui_detach_from_parent(b)
            tepui_unref_widget(b)
        }
        if let b = toolbarTrailingBoxes.removeValue(forKey: handle) { tepui_unref_widget(b) }
        toolbarContentBoxes.removeValue(forKey: handle)
        toolbarBottomBars.removeValue(forKey: handle)
        appliedAdwaitaClasses.removeValue(forKey: handle)
        if widgetCSSRules.removeValue(forKey: handle) != nil {
            markSharedCSSDirty()
        }

        slotsOutsideLayout.remove(handle)
        if let ptr = nativePointers.removeValue(forKey: handle) {
            if kind == .contextMenu {
                tepui_detach_context_menu_gesture(ptr)
            }
            tepui_detach_shortcut_controller(ptr)
            tepui_detach_hover_controller(ptr)
            tepui_detach_focus_controller(ptr)
            tepui_detach_long_press(ptr)
            tepui_detach_key_controller(ptr)
            tepui_detach_drag_source(ptr)
            tepui_detach_drop_target(ptr)
            tepui_detach_secondary_drag_gesture(ptr)
            tepui_detach_scroll_wheel_controller(ptr)
            if let id = clickSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(ptr, id)
            }
            if sliderTicks.removeValue(forKey: handle) != nil { tepui_slider_disconnect_held(ptr) }
            if let id = boolSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(toggleSw ?? ptr, id)
            }
            if let id = textSignalIDs.removeValue(forKey: handle) {
                if kind == .textEditor {
                    tepui_disconnect_text_view_handler(editorView ?? ptr, id)
                } else {
                    tepui_disconnect_handler(searchEntry ?? ptr, id)
                }
            }
            if let id = doubleSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(stepSpin ?? ptr, id)
            }
            if let id = selectionSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(pickerCtrl ?? ptr, id)
            }
            tepui_unref_widget(ptr)
        }
        lastDropdownOptions.removeValue(forKey: handle)
        tabSwitcherBoxes.removeValue(forKey: handle)
        tabContentBoxes.removeValue(forKey: handle)
        commandMenuBarBoxes.removeValue(forKey: handle)
        commandMenuContentBoxes.removeValue(forKey: handle)
        tableHeaderBoxes.removeValue(forKey: handle)
        callbackContexts.removeValue(forKey: handle)
        if hadNavigationTitle, let formerParent {
            refreshAncestorNavigationChrome(from: formerParent)
        }
        #endif
    }

    public func setChildren(_ children: [WidgetHandle], of parent: WidgetHandle) {
        if let oldChildren = childMap[parent] {
            for child in oldChildren where parentMap[child] == parent {
                parentMap.removeValue(forKey: child)
                stackPlaces.removeValue(forKey: child)
                placedInHeight.remove(child)
            }
        }
        childMap[parent] = children
        for child in children {
            parentMap[child] = parent
        }
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let parentPtr = nativePointers[parent],
              let descriptor = liveWidgets[parent] else {
            return
        }
        let childPtrs: [UnsafeMutablePointer<GtkWidget>?] = children.map { nativePointers[$0] }
        defer { placeInScroll(around: parent) }
        switch descriptor.kind {
        case .vStack where descriptor.properties.hostsCommandMenus == true:
            let parts = GTK4StyleRenderer.partitionCommandMenuHost(
                children: children,
                descriptors: liveWidgets
            )
            let barBox: UnsafeMutablePointer<GtkWidget>
            let contentBox: UnsafeMutablePointer<GtkWidget>
            if let existingBar = commandMenuBarBoxes[parent],
               let existingContent = commandMenuContentBoxes[parent] {
                barBox = existingBar
                contentBox = existingContent
            } else if let newBar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 2),
                      let sep = gtk_separator_new(GTK_ORIENTATION_HORIZONTAL),
                      let newContent = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) {
                tepui_widget_add_css_class(newBar, "menubar")
                tepui_apply_margins(newBar, 2, 2, 4, 4)
                gtk_widget_set_hexpand(newBar, 1)
                gtk_widget_set_hexpand(newContent, 1)
                gtk_widget_set_vexpand(newContent, 1)
                let layout: [UnsafeMutablePointer<GtkWidget>?] = [newBar, sep, newContent]
                layout.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
                }
                commandMenuBarBoxes[parent] = newBar
                commandMenuContentBoxes[parent] = newContent
                barBox = newBar
                contentBox = newContent
            } else {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
                }
                break
            }
            let menuPtrs: [UnsafeMutablePointer<GtkWidget>?] = parts.menus.map { handle in
                if let ptr = nativePointers[handle] {
                    tepui_widget_add_css_class(ptr, "flat")
                    return ptr
                }
                return nil
            }
            let contentPtrs: [UnsafeMutablePointer<GtkWidget>?] = parts.content.map { nativePointers[$0] }
            menuPtrs.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(barBox, buf.baseAddress, Int32(buf.count))
            }
            contentPtrs.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(contentBox, buf.baseAddress, Int32(buf.count))
            }
        case .table:
            layoutTable(parent: parent, parentPtr: parentPtr, descriptor: descriptor, rowHandles: children)
        case .grid:
            layoutGrid(parent: parent, parentPtr: parentPtr, descriptor: descriptor, children: children)
        case .gridRow:
            // GridRow children are placed directly into the enclosing GtkGrid by `layoutGrid`.
            if let gridParent = parentMap[parent],
               liveWidgets[gridParent]?.kind == .grid,
               let gridPtr = nativePointers[gridParent],
               let gridDesc = liveWidgets[gridParent] {
                layoutGrid(parent: gridParent, parentPtr: gridPtr, descriptor: gridDesc, children: childMap[gridParent] ?? [])
            } else {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
                }
            }
        case .lazyVGrid, .lazyHGrid:
            layoutLazyGrid(parent: parent, parentPtr: parentPtr, descriptor: descriptor, children: children)
        case .zStack:
            let zAlign = descriptor.properties.alignment ?? .center
            let defaultH: Int32 = switch zAlign.horizontal.kind {
            case .leading, .listRowSeparatorLeading: 1
            case .center: 2
            case .trailing, .listRowSeparatorTrailing: 3
            }
            let defaultV: Int32 = switch zAlign.vertical.kind {
            case .top, .firstTextBaseline: 1
            case .center: 2
            case .bottom, .lastTextBaseline: 3
            }
            var hCodes: [Int32] = []
            var vCodes: [Int32] = []
            hCodes.reserveCapacity(children.count)
            vCodes.reserveCapacity(children.count)
            let isCustomLayoutZStack = descriptor.properties.gestureKind == "geometry"
            for childHandle in children {
                let childDesc = liveWidgets[childHandle]
                let childFrame = childDesc?.properties.frame
                let isBackdropKind: Bool = if let kind = childDesc?.kind {
                    switch kind {
                    case .color, .shape, .linearGradient, .radialGradient, .canvas: true
                    default: false
                    }
                } else {
                    false
                }
                let isContainerKind: Bool = if let kind = childDesc?.kind {
                    switch kind {
                    case .vStack, .zStack, .list, .table, .form, .scrollView,
                         .navigationSplitView, .navigationStack, .tabView,
                         .sheet, .popover, .alert, .confirmationDialog, .contextMenu, .group:
                        true
                    default:
                        false
                    }
                } else {
                    false
                }
                let fillContainerH: Bool = if isCustomLayoutZStack {
                    false
                } else if isBackdropKind && childFrame?.width == nil {
                    true
                } else if zAlign == .center, childFrame == nil, isContainerKind {
                    true
                } else {
                    false
                }
                let fillContainerV: Bool = if isCustomLayoutZStack {
                    false
                } else if isBackdropKind && childFrame?.height == nil {
                    true
                } else if zAlign == .center, childFrame == nil, isContainerKind {
                    true
                } else {
                    false
                }
                let childExpandsH = !isCustomLayoutZStack && expandsHorizontally(childHandle)
                let childExpandsV = !isCustomLayoutZStack && expandsVertically(childHandle)
                if let childPtr = nativePointers[childHandle] {
                    let isSizing = sizingChildren(of: parent).contains(childHandle)
                    if childExpandsH { gtk_widget_set_hexpand(childPtr, isSizing ? 1 : 0) }
                    if isBackdropKind, childDesc?.kind != .canvas {
                        gtk_widget_set_vexpand(childPtr, isSizing && !isCustomLayoutZStack && expandsVertically(childHandle) ? 1 : 0)
                    }
                }
                if !isCustomLayoutZStack, childDesc?.kind == .canvas,
                   childFrame?.width == nil, childFrame?.height == nil,
                   let childPtr = nativePointers[childHandle] {
                    tepui_drawing_area_set_content_size(childPtr, 1, 1)
                    tepui_widget_set_expand(childPtr, 1, 1)
                    tepui_widget_set_align(childPtr, 0, 0)
                }
                if !isCustomLayoutZStack { stackPlaces[childHandle] = (defaultH, defaultV) }
                hCodes.append((childFrame?.maxWidth == .infinity || fillContainerH || childExpandsH) ? 0 : defaultH)
                vCodes.append((childFrame?.maxHeight == .infinity || fillContainerV || childExpandsV) ? 0 : defaultV)
            }
            childPtrs.withUnsafeBufferPointer { ptrBuf in
                hCodes.withUnsafeBufferPointer { hBuf in
                    vCodes.withUnsafeBufferPointer { vBuf in
                        let sizedBy = descriptor.properties.stackSizedBy
                        if isCustomLayoutZStack || (sizedBy == "last" && children.count > 1) {
                            tepui_overlay_set_children_unmeasured(
                                parentPtr,
                                ptrBuf.baseAddress,
                                hBuf.baseAddress,
                                vBuf.baseAddress,
                                Int32(ptrBuf.count),
                                isCustomLayoutZStack ? 0 : 1
                            )
                        } else {
                            tepui_overlay_clear_and_set(
                                parentPtr,
                                ptrBuf.baseAddress,
                                Int32(ptrBuf.count),
                                hBuf.baseAddress,
                                vBuf.baseAddress,
                                sizedBy == "first" ? 1 : 0
                            )
                        }
                    }
                }
            }
            if isCustomLayoutZStack {
                for childHandle in children {
                    syncCustomLayoutSlotPosition(slotHandle: childHandle, refreshChildCSS: true)
                }
            }
            if descriptor.properties.frame?.width != nil || descriptor.properties.frame?.height != nil {
                for childHandle in children {
                    refreshScaledPicturesRecursively(under: childHandle)
                }
            }
        case .searchBar:
            ensureSearchBarStructure(for: parent, outerBox: parentPtr)
            if let contentBox = searchBarContentBoxes[parent] {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(contentBox, buf.baseAddress, Int32(buf.count))
                }
            }
        case .navigationStack:
            ensureNavigationStackStructure(for: parent, toolbarView: parentPtr)
            if let contentBox = navStackContentBoxes[parent] {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(contentBox, buf.baseAddress, Int32(buf.count))
                }
                children.forEach(givePageRoom)
            }
            updateNavigationStackHeader(for: parent)
            hoistDescendantToolbars(under: parent)
        case .contentUnavailable:
            if childPtrs.isEmpty {
                tepui_status_page_set_child(parentPtr, nil)
            } else if let customBox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8) {
                tepui_widget_set_align(customBox, 2, 2)
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(customBox, buf.baseAddress, Int32(buf.count))
                }
                tepui_status_page_set_child(parentPtr, customBox)
                let title = descriptor.properties.title ?? ""
                let icon = descriptor.properties.systemImage ?? ""
                if title.isEmpty && icon.isEmpty {
                    tepui_status_page_configure_optional(parentPtr, "", descriptor.properties.subtitle ?? "", nil)
                }
            }
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
            // Only the base view (child[0]) lives inline in the host container;
            // presented content / alert actions / context menu items live in native modals.
            var baseOnly: [UnsafeMutablePointer<GtkWidget>?] = []
            if let firstHandle = children.first,
               let firstPtr = nativePointers[firstHandle],
               let firstDesc = liveWidgets[firstHandle] {
                baseOnly.append(firstPtr)
                let parentFillsH = descriptor.properties.frame?.maxWidth == .infinity
                let parentFillsV = descriptor.properties.frame?.maxHeight == .infinity
                let childExpH = firstDesc.properties.frame?.width == nil && expandsHorizontally(firstHandle)
                let childExpV = firstDesc.properties.frame?.height == nil && expandsVertically(firstHandle)
                if firstDesc.properties.frame?.width == nil && (parentFillsH || childExpH) {
                    gtk_widget_set_hexpand(firstPtr, 1)
                    tepui_widget_set_align(firstPtr, 0, -1)
                }
                if firstDesc.properties.frame?.height == nil && (parentFillsV || childExpV) {
                    gtk_widget_set_vexpand(firstPtr, 1)
                    tepui_widget_set_align(firstPtr, -1, 0)
                }
                if descriptor.properties.frame?.width == nil && descriptor.properties.fixedSizeHorizontal != true && childExpH {
                    gtk_widget_set_hexpand(parentPtr, 1)
                    tepui_widget_set_align(parentPtr, 0, -1)
                }
                if descriptor.properties.frame?.height == nil && descriptor.properties.fixedSizeVertical != true && childExpV {
                    gtk_widget_set_vexpand(parentPtr, 1)
                    tepui_widget_set_align(parentPtr, -1, 0)
                }
            } else if let first = childPtrs.first ?? nil {
                baseOnly.append(first)
            }
            baseOnly.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
            syncPresentation(for: parent)
        case .vStack:
            let crossAlign: Int32 = switch descriptor.properties.horizontalAlignment?.kind ?? .center {
            case .leading, .listRowSeparatorLeading: 1
            case .center: 2
            case .trailing, .listRowSeparatorTrailing: 3
            }
            let hasExpandingContent = children.contains { childHandle in
                guard let childDesc = liveWidgets[childHandle], childDesc.kind != .spacer else { return false }
                return childDesc.properties.frame?.height == nil && expandsVertically(childHandle)
            }
            var anyChildExpandsV = false
            for childHandle in children {
                guard let childPtr = nativePointers[childHandle],
                      let childDesc = liveWidgets[childHandle] else { continue }
                if childDesc.kind == .spacer {
                    // When a sibling already expands vertically (e.g., GeometryReader, ScrollView, List,
                    // or flexible content), yield extra height to it instead of splitting 50/50 in GtkBox.
                    tepui_widget_set_expand(childPtr, 0, hasExpandingContent ? 0 : 1)
                    anyChildExpandsV = true
                    if let minLen = childDesc.properties.minLength, minLen > 0 {
                        tepui_widget_set_size_request(childPtr, -1, Int32(minLen.rounded()))
                    }
                } else {
                    if childDesc.kind == .divider {
                        tepui_orientable_set_vertical(childPtr, 0)
                    }
                    let childExpandsH = childDesc.properties.frame?.width == nil && expandsHorizontally(childHandle)
                    stackPlaces[childHandle] = (crossAlign, -1)
                    if childExpandsH {
                        gtk_widget_set_hexpand(childPtr, 1)
                        tepui_widget_set_align(childPtr, 0, -1)
                    } else if childDesc.properties.frame?.width != nil || !shouldFillHorizontallyInVStack(childHandle) {
                        tepui_widget_set_align(childPtr, crossAlign, -1)
                    }
                    if childDesc.properties.frame?.height == nil && expandsVertically(childHandle) {
                        anyChildExpandsV = true
                        gtk_widget_set_vexpand(childPtr, 1)
                        tepui_widget_set_align(childPtr, -1, 0)
                    }
                }
            }
            if anyChildExpandsV && descriptor.properties.frame?.height == nil && descriptor.properties.fixedSizeVertical != true {
                gtk_widget_set_vexpand(parentPtr, 1)
                tepui_widget_set_align(parentPtr, -1, 0)
            }
            tepui_stack_set_shares(parentPtr, children.contains { hasFixedRatio($0) } ? 1 : 0)
            let ordered = descriptor.properties.sectionPart == .section ? partsOfSection(children, in: parentPtr) : childPtrs
            ordered.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .hStack:
            let crossAlign: Int32 = switch descriptor.properties.verticalAlignment?.kind ?? .center {
            case .top, .firstTextBaseline: 1
            case .center: 2
            case .bottom, .lastTextBaseline: 3
            }
            let hasSpacer = children.contains { liveWidgets[$0]?.kind == .spacer }
            // A spacer gets only its least length beside what fills the row.
            let filling = Set(children.filter { child in
                guard let view = liveWidgets[child], view.properties.frame?.width == nil else { return false }
                return (fillsItsRoom(view.kind) || Self.takesRowWidth.contains(view.kind)) && expandsHorizontally(child)
            })
            for childHandle in children {
                guard let childPtr = nativePointers[childHandle],
                      let childDesc = liveWidgets[childHandle] else { continue }
                if childDesc.kind == .spacer {
                    tepui_widget_set_expand(childPtr, filling.isEmpty ? 1 : 0, 0)
                    if let minLen = childDesc.properties.minLength, minLen > 0 {
                        tepui_widget_set_size_request(childPtr, Int32(minLen.rounded()), -1)
                    }
                } else {
                    if childDesc.kind == .divider {
                        tepui_orientable_set_vertical(childPtr, 1)
                    }
                    stackPlaces[childHandle] = (-1, crossAlign)
                    if childDesc.properties.frame?.height == nil && expandsVertically(childHandle) {
                        gtk_widget_set_vexpand(childPtr, 1)
                        tepui_widget_set_align(childPtr, -1, 0)
                    } else if childDesc.properties.frame?.height == nil && hasFixedRatio(childHandle) {
                        stackPlaces[childHandle] = (-1, 0)
                        tepui_widget_set_align(childPtr, -1, 0)
                    } else if childDesc.properties.frame == nil || childDesc.properties.frame?.height != nil {
                        tepui_widget_set_align(childPtr, -1, crossAlign)
                    }
                    if (!hasSpacer || filling.contains(childHandle)) && childDesc.properties.frame?.width == nil && expandsHorizontally(childHandle) {
                        gtk_widget_set_hexpand(childPtr, 1)
                    }
                }
            }
            tepui_stack_set_shares(parentPtr, children.contains { hasFixedRatio($0) } ? 1 : 0)
            let ordered = descriptor.properties.sectionPart == .section ? partsOfSection(children, in: parentPtr) : childPtrs
            ordered.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .tableRow:
            childPtrs.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .group where descriptor.properties.windowTabs != nil:
            syncWindowTabs(of: parent, ptr: parentPtr)
            for child in children {
                guard let childPtr = nativePointers[child] else { continue }
                gtk_widget_set_hexpand(childPtr, 1)
                gtk_widget_set_vexpand(childPtr, 1)
                tepui_widget_set_align(childPtr, expandsHorizontally(child) ? 0 : 2, expandsVertically(child) ? 0 : 2)
            }
            gtk_widget_set_hexpand(parentPtr, 1)
            gtk_widget_set_vexpand(parentPtr, 1)
            tepui_widget_set_align(parentPtr, 0, 0)
            let strip: [UnsafeMutablePointer<GtkWidget>?] = [windowTabStrips[parent]]
            (strip + childPtrs).withUnsafeBufferPointer { tepui_box_clear_and_append(parentPtr, $0.baseAddress, Int32($0.count)) }
        case .group:
            let boxPtr = tepui_geometry_clamp_get_box(parentPtr) ?? parentPtr
            let isGeometry = descriptor.properties.gestureKind == "geometry"
            let isLayoutSlot = isGeometry && isCustomLayoutSlot(parent)
            let parentFillsH = descriptor.properties.frame?.maxWidth == .infinity && !isLayoutSlot
            let parentFillsV = descriptor.properties.frame?.maxHeight == .infinity && !isLayoutSlot
            var anyChildExpandsH = false
            var anyChildExpandsV = false
            for childHandle in children {
                guard let childPtr = nativePointers[childHandle],
                      let childDesc = liveWidgets[childHandle] else { continue }
                let childExpH = childDesc.properties.frame?.width == nil && expandsHorizontally(childHandle)
                let childExpV = childDesc.properties.frame?.height == nil && expandsVertically(childHandle)
                if childExpH { anyChildExpandsH = true }
                if childExpV { anyChildExpandsV = true }
                if !isGeometry, children.count == 1, let frame = descriptor.properties.frame {
                    let childExpV = childExpV || pushesApart(childHandle)
                    // The frame's alignment places what is smaller than it.
                    let fillsH = childExpH || shouldFillHorizontallyInVStack(childHandle)
                    let hCode: Int32 = switch frame.alignment.horizontal.kind {
                    case .leading, .listRowSeparatorLeading: 1
                    case .center: 2
                    case .trailing, .listRowSeparatorTrailing: 3
                    }
                    let vCode: Int32 = switch frame.alignment.vertical.kind {
                    case .top, .firstTextBaseline: 1
                    case .center: 2
                    case .bottom, .lastTextBaseline: 3
                    }
                    if fillsH { gtk_widget_set_hexpand(childPtr, 1) }
                    gtk_widget_set_vexpand(childPtr, 1)
                    if !childExpV { placedInHeight.insert(childHandle) }
                    stackPlaces[childHandle] = (fillsH ? 0 : hCode, childExpV ? 0 : vCode)
                    tepui_widget_set_align(childPtr, fillsH ? 0 : hCode, childExpV ? 0 : vCode)
                    if !parentFillsV, !childExpV { gtk_widget_set_vexpand(parentPtr, 0) }
                    continue
                }
                if childDesc.properties.frame?.width == nil && (parentFillsH || childExpH) {
                    gtk_widget_set_hexpand(childPtr, 1)
                    tepui_widget_set_align(childPtr, 0, -1)
                }
                if childDesc.properties.frame?.height == nil && (parentFillsV || childExpV) {
                    gtk_widget_set_vexpand(childPtr, 1)
                    tepui_widget_set_align(childPtr, -1, 0)
                }
                if isGeometry, !isLayoutSlot, !childExpV, !pushesApart(childHandle) {
                    // What a GeometryReader shows starts at its top.
                    stackPlaces[childHandle] = (-1, 1)
                    tepui_widget_set_align(childPtr, -1, 1)
                }
            }
            if !isLayoutSlot {
                if descriptor.properties.frame?.width == nil && descriptor.properties.fixedSizeHorizontal != true && (anyChildExpandsH || (isGeometry && descriptor.properties.frame?.maxWidth != nil)) {
                    gtk_widget_set_hexpand(parentPtr, 1)
                    tepui_widget_set_align(parentPtr, 0, -1)
                }
                if descriptor.properties.frame?.height == nil && descriptor.properties.fixedSizeVertical != true && anyChildExpandsV {
                    gtk_widget_set_vexpand(parentPtr, 1)
                    tepui_widget_set_align(parentPtr, -1, 0)
                    if isGeometry {
                        gtk_widget_set_vexpand(boxPtr, 1)
                    }
                }
            }
            childPtrs.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(boxPtr, buf.baseAddress, Int32(buf.count))
            }
            if isGeometry {
                syncCustomLayoutSlotPosition(slotHandle: parent, refreshChildCSS: true)
            }
            syncFixedRatio(of: parent, ptr: parentPtr)
        case .form:
            if let formBox = tepui_form_get_box(parentPtr) {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(formBox, buf.baseAddress, Int32(buf.count))
                }
            }
        case .section:
            var shown = childPtrs
            let rows = selectableRows(ofSection: parent)
            if !rows.isEmpty || tepui_list_box_unwrap(parentPtr) != nil {
                let rowBox = tepui_list_box_unwrap(parentPtr) ?? makeSectionRows(parent, parentPtr)
                Array(childPtrs[rows]).withUnsafeBufferPointer { buf in
                    tepui_list_box_clear_and_append(rowBox, buf.baseAddress, Int32(buf.count))
                }
                if !rows.isEmpty { shown.replaceSubrange(rows, with: [rowBox]) }
                colorRows(children)
                spaceRows(of: parent)
            }
            shown.withUnsafeBufferPointer { buf in
                tepui_preferences_group_set_children(parentPtr, buf.baseAddress, Int32(buf.count))
            }
            showListSelection(of: parent)
        case .swipeActions:
            let base = childPtrs.count > 0 ? childPtrs[0] : nil
            let actionsWidget = childPtrs.count > 1 ? childPtrs[1] : nil
            let isLeading = descriptor.properties.subtitle == "leading"
            tepui_swipe_actions_configure(parentPtr, base, actionsWidget, isLeading ? 1 : 0)
            syncOpening(of: parent, parentPtr)
        case .inspector:
            let base = childPtrs.count > 0 ? childPtrs[0] : nil
            let panel = childPtrs.count > 1 ? childPtrs[1] : nil
            let showSidebar = descriptor.properties.isPresented == true && panel != nil
            tepui_inspector_configure(parentPtr, base, panel, showSidebar ? 1 : 0, inspectorWidth(in: parent))
        case .toolbar:
            ensureToolbarStructure(for: parent, toolbarView: parentPtr)
            var leading: [UnsafeMutablePointer<GtkWidget>?] = []
            var principal: [UnsafeMutablePointer<GtkWidget>?] = []
            var titleMenu: [UnsafeMutablePointer<GtkWidget>?] = []
            var trailing: [UnsafeMutablePointer<GtkWidget>?] = []
            var content: [UnsafeMutablePointer<GtkWidget>?] = []
            var bottom: [UnsafeMutablePointer<GtkWidget>?] = []
            for handle in children {
                guard let ptr = nativePointers[handle] else { continue }
                if let placement = liveWidgets[handle]?.properties.toolbarPlacement {
                    switch GTK4StyleRenderer.toolbarSlot(for: placement) {
                    case "leading": leading.append(ptr)
                    case "principal": principal.append(ptr)
                    case "titleMenu": titleMenu.append(ptr)
                    case "trailing": trailing.append(ptr)
                    case "bottom": bottom.append(ptr)
                    default:
                        // Hidden on desktop (e.g. .keyboard placement)
                        tepui_detach_from_parent(ptr)
                        tepui_widget_set_visible(ptr, 0)
                    }
                } else {
                    content.append(ptr)
                }
            }
            if let leadingBox = toolbarLeadingBoxes[parent],
               let principalBox = toolbarPrincipalBoxes[parent],
               let titleMenuBox = toolbarTitleMenuBoxes[parent],
               let trailingBox = toolbarTrailingBoxes[parent],
               let contentBox = toolbarContentBoxes[parent],
               let bottomBar = toolbarBottomBars[parent] {
                leading.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(leadingBox, buf.baseAddress, Int32(buf.count))
                }
                principal.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(principalBox, buf.baseAddress, Int32(buf.count))
                }
                titleMenu.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(titleMenuBox, buf.baseAddress, Int32(buf.count))
                }
                trailing.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(trailingBox, buf.baseAddress, Int32(buf.count))
                }
                content.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(contentBox, buf.baseAddress, Int32(buf.count))
                }
                bottom.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(bottomBar, buf.baseAddress, Int32(buf.count))
                }
                syncToolbarPlacement(for: parent)
            }
        case .tabView:
            if let contentBox = tabContentBoxes[parent] {
                let pages = descriptor.properties.tabParts == nil ? childPtrs : Array(childPtrs.prefix(1))
                pages.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(contentBox, buf.baseAddress, Int32(buf.count))
                }
                children.prefix(pages.count).forEach(givePageRoom)
                placeTabParts(of: parent, children: children)
            } else {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
                }
            }
        case .menu:
            let hasCustomLabel = (descriptor.properties.title ?? "").isEmpty && childPtrs.count >= 2
            if hasCustomLabel, let labelPtr = childPtrs.last ?? nil {
                tepui_menu_button_set_child(parentPtr, labelPtr)
            }
            if let menuBox = tepui_menu_button_get_box(parentPtr) {
                let itemPtrs = hasCustomLabel ? Array(childPtrs.dropLast()) : childPtrs
                itemPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(menuBox, buf.baseAddress, Int32(buf.count))
                }
            }
        case .hSplitView, .vSplitView:
            let startChild = childPtrs.count > 0 ? childPtrs[0] : nil
            let endChild = childPtrs.count > 1 ? childPtrs[1] : nil
            tepui_paned_set_children(parentPtr, startChild, endChild)
        case .list:
            childPtrs.withUnsafeBufferPointer { buf in
                tepui_list_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
            syncRowSeparators(in: parent)
            colorRows(children)
            spaceRows(of: parent)
            spaceSections(of: parent)
            for child in children where liveWidgets[child]?.kind == .section { tepui_list_row_ignore(nativePointers[child]) }
            showListSelection(of: parent)
        case .scrollView:
            tepui_scrolled_window_set_child(parentPtr, childPtrs.first ?? nil)
            let allowH = descriptor.properties.scrollAxes?.contains(.horizontal) ?? false
            let allowV = descriptor.properties.scrollAxes?.contains(.vertical) ?? true
            if let childHandle = children.first,
               let childPtr = nativePointers[childHandle],
               let childDesc = liveWidgets[childHandle] {
                if allowV && childDesc.properties.frame?.maxHeight != .infinity && !expandsVertically(childHandle) {
                    tepui_widget_set_align(childPtr, -1, 1)
                }
                placeInScroll(childHandle)
                if let alignment = descriptor.properties.scrollAlignment {
                    func code(_ place: CGFloat) -> Int32 { place < 0.25 ? 1 : place > 0.75 ? 3 : 2 }
                    tepui_widget_set_align(childPtr, allowH ? code(alignment.x) : -1, allowV && !expandsVertically(childHandle) ? code(alignment.y) : -1)
                }
                if allowH {
                    refreshHorizontalScrollLabelsRecursively(under: childHandle)
                }
            }
        case .groupBox:
            let content = childPtrs.count > 0 ? childPtrs[0] : nil
            let customLabel = childPtrs.count > 1 ? childPtrs[1] : nil
            tepui_group_box_configure(parentPtr, descriptor.properties.title, customLabel, content)
        case .disclosureGroup:
            let hasCustomLabel = (descriptor.properties.title ?? "").isEmpty && !children.isEmpty
            if hasCustomLabel {
                tepui_expander_set_label_widget(parentPtr, childPtrs[0])
                tepui_expander_set_child(parentPtr, childPtrs.count > 1 ? childPtrs[1] : nil)
            } else {
                tepui_expander_set_child(parentPtr, childPtrs.first ?? nil)
            }
        case .button, .navigationLink, .link:
            if let first = childPtrs.first ?? nil {
                tepui_button_set_child(parentPtr, first)
            }
            if descriptor.properties.frame?.width == nil && expandsHorizontally(parent) {
                gtk_widget_set_hexpand(parentPtr, 1)
                tepui_widget_set_align(parentPtr, 0, -1)
            }
        case .navigationSplitView:
            if let sw = descriptor.properties.sidebarWidth, sw > 0 {
                tepui_split_view_set_sidebar_width(parentPtr, sw)
            }
            let splitOwnsWindowChrome = managesWindowChrome && rootContainsNavigationChrome()
            let showWinButtons: Int32 = splitOwnsWindowChrome ? 1 : 0
            if descriptor.properties.columnVisibility == "detailOnly" && children.count == 1 {
                let detail = childPtrs[0]
                let detailTitle = resolvedNavigationTitle(for: children[0]) ?? ""
                tepui_split_view_set_panes(parentPtr, nil, "", detail, detailTitle, showWinButtons)
                tepui_split_view_set_collapsed(parentPtr, 1, 1)
                let nestedHandled = configureSplitPaneNestedNavStackChrome(
                    under: children[0], showStart: splitOwnsWindowChrome, showEnd: splitOwnsWindowChrome
                )
                splitPaneNestedNavHandled[parent] = (false, nestedHandled)
            } else if children.count >= 3, let middlePaned = tepui_split_view_middle_paned(parentPtr) {
                let sidebar = childPtrs[0]
                let middle = childPtrs[1]
                let detail = childPtrs[2]
                let middleHidden = descriptor.properties.contentColumnWidth == 0
                    || liveWidgets[children[1]]?.properties.sidebarWidth == 0
                    || liveWidgets[children[1]]?.properties.frame?.width == 0
                if middleHidden, let middle {
                    tepui_widget_set_visible(middle, 0)
                }
                let contentChild: UnsafeMutablePointer<GtkWidget>? = middleHidden ? detail : {
                    let isNew = tepui_paned_has_start_child(middlePaned, middle) == 0
                    tepui_paned_set_children(middlePaned, middle, detail)
                    // A column that stays keeps the width the user gave it.
                    guard isNew else { return middlePaned }
                    let contentW = descriptor.properties.contentColumnWidth
                        ?? liveWidgets[children[1]]?.properties.sidebarWidth
                        ?? 280.0
                    tepui_paned_configure_middle_column(middlePaned, Int32(contentW.rounded()))
                    return middlePaned
                }()
                let sidebarTitle = resolvedNavigationTitle(for: children[0]) ?? ""
                let detailTitle = resolvedNavigationTitle(for: children[2]) ?? resolvedNavigationTitle(for: children[1]) ?? ""
                tepui_split_view_set_panes(parentPtr, sidebar, sidebarTitle, contentChild, detailTitle, showWinButtons)
                tepui_split_view_set_collapsed(parentPtr, 0, 1)
                let sidebarNested = configureSplitPaneNestedNavStackChrome(
                    under: children[0], showStart: splitOwnsWindowChrome, showEnd: false
                )
                let detailNested = configureSplitPaneNestedNavStackChrome(
                    under: children[2], showStart: false, showEnd: splitOwnsWindowChrome
                )
                splitPaneNestedNavHandled[parent] = (sidebarNested, detailNested)
            } else {
                let sidebar = childPtrs.count > 0 ? childPtrs[0] : nil
                let detail = childPtrs.count > 1 ? childPtrs[1] : nil
                let sidebarTitle = children.count > 0 ? resolvedNavigationTitle(for: children[0]) : nil
                let detailTitle = children.count > 1 ? resolvedNavigationTitle(for: children[1]) : nil
                tepui_split_view_set_panes(parentPtr, sidebar, sidebarTitle ?? "", detail, detailTitle ?? "", showWinButtons)
                tepui_split_view_set_collapsed(parentPtr, 0, 1)
                let sidebarNested = children.count > 0
                    ? configureSplitPaneNestedNavStackChrome(under: children[0], showStart: splitOwnsWindowChrome, showEnd: false)
                    : false
                let detailNested = children.count > 1
                    ? configureSplitPaneNestedNavStackChrome(under: children[1], showStart: false, showEnd: splitOwnsWindowChrome)
                    : false
                splitPaneNestedNavHandled[parent] = (sidebarNested, detailNested)
            }
            hoistDescendantToolbars(under: parent)
            updateSplitViewPaneHeaderVisibility(for: parent)
            if let sidebarRoot = children.first, descriptor.properties.columnVisibility != "detailOnly" {
                applySidebarListStyleIfUnstyled(under: sidebarRoot)
            }
        default:
            break
        }
        for child in children where liveWidgets[child]?.properties.lazyRows != nil { settleLazyRows(around: child) }
        if let before = heightsOfGrowing.removeValue(forKey: parent), let row = children.last.flatMap({ nativePointers[$0] }),
           let panel = tepui_slot_get_panel(row) {
            // Their heights depend on their styles.
            flushSharedCSSProvider()
            let growth = tepui_measure_at_own_width(panel) - before
            if abs(growth) >= 0.5 { tepui_scroll_for_growth_above(panel, growth) }
        }
        // Also ensure native `GtkPicture` assets and descendant text respect fixed-size ancestor frames once attached.
        if descriptor.properties.frame?.width != nil || descriptor.properties.frame?.height != nil {
            for child in children {
                refreshScaledPicturesRecursively(under: child)
            }
        }
        if hasFiniteWidthConstraint(atOrAbove: parent) {
            refreshConstrainedTextFit(in: parent)
        }
        // Children arriving under a container marked accessibilityHidden(true) inherit hidden state.
        if isAccessibilityHidden(parent) || descriptor.properties.readsOnlyItsLabel {
            for child in children {
                applyAccessibilityHiddenRecursively(handle: child, hidden: true)
            }
        }
        // Children arriving under wrapper containers (.toolbar, .searchBar, .group, etc.)
        // may carry a .navigationTitle for an ancestor NavigationStack / NavigationSplitView.
        refreshAncestorNavigationChrome(from: parent)
        // If attaching children introduced or removed a top-level NavigationSplitView / NavigationStack
        // beneath transparent root wrappers (.sheet / .zStack / .group), refresh window chrome.
        if managesWindowChrome, let root = rootHandle {
            let nowHasChrome = rootContainsNavigationChrome() || rootHidesWindowToolbar()
            if lastRootHadNavigationChrome != nowHasChrome {
                lastRootHadNavigationChrome = nowHasChrome
                onRootChanged?(nativePointers[root])
            }
        }
        #endif
    }

    /// Returns `true` when any mounted view requests `.toolbar(.hidden, for: .windowToolbar)`.
    public func rootHidesWindowToolbar() -> Bool {
        liveWidgets.values.contains { $0.properties.hidesWindowToolbar == true }
    }

    /// Returns `true` when the root widget or a direct transparent wrapper chain (.sheet, .alert,
    /// .zStack, .group) hosts a top-level `NavigationStack` or `NavigationSplitView` that provides
    /// its own `AdwHeaderBar` window chrome.
    public func rootContainsNavigationChrome() -> Bool {
        guard let root = rootHandle else { return false }
        return containsTopLevelNavigationChrome(handle: root, depth: 0)
    }

    private func containsTopLevelNavigationChrome(handle: WidgetHandle, depth: Int) -> Bool {
        guard depth < 96, let kind = liveWidgets[handle]?.kind else { return false }
        switch kind {
        case .navigationStack, .navigationSplitView:
            return true
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
            if let base = childMap[handle]?.first {
                return containsTopLevelNavigationChrome(handle: base, depth: depth + 1)
            }
            return false
        case .zStack, .group, .toolbar:
            for child in childMap[handle] ?? [] {
                if containsTopLevelNavigationChrome(handle: child, depth: depth + 1) {
                    return true
                }
            }
            return false
        case .vStack:
            let kids = childMap[handle] ?? []
            if kids.count == 1, let sole = kids.first {
                return containsTopLevelNavigationChrome(handle: sole, depth: depth + 1)
            }
            return false
        default:
            return false
        }
    }

    public func setRoot(_ handle: WidgetHandle?) {
        rootHandle = handle
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive {
            if let handle, managesWindowChrome, liveWidgets[handle]?.kind == .navigationStack,
               let hb = navStackHeaderBars[handle] {
                tepui_header_bar_set_show_title_buttons(hb, 1, 1)
            }
            lastRootHadNavigationChrome = rootContainsNavigationChrome() || rootHidesWindowToolbar()
            onRootChanged?(handle.flatMap { nativePointers[$0] })
        }
        #endif
    }

    public func setAction(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle) {
        actions[handle] = action
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let kind = liveWidgets[handle]?.kind,
              let ctx = callbackContexts[handle] else {
            return
        }
        if let oldID = clickSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(ptr, oldID)
        }
        if action != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            if kind == .button || kind == .navigationLink {
                let signalID = tepui_connect_clicked(ptr, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeClick(box.handle)
                    }
                }, rawCtx)
                clickSignalIDs[handle] = signalID
            } else if kind == .link {
                clickSignalIDs[handle] = tepui_connect_activate_link(ptr, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated { box.backend?.handleNativeClick(box.handle) }
                }, rawCtx)
            } else if kind == .textField || kind == .secureField {
                let signalID = tepui_connect_entry_activate(ptr, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeClick(box.handle)
                    }
                }, rawCtx)
                clickSignalIDs[handle] = signalID
            } else if kind == .group && liveWidgets[handle]?.properties.gestureKind == "refresh" {
                tepui_attach_key_controller(ptr, { raw, keyval, state in
                    guard let raw else { return 0 }
                    let isF5 = keyval == 0xffc2
                    let isCtrlR = (keyval == 0x0072 || keyval == 0x0052) && ((state & (1 << 2)) != 0)
                    guard isF5 || isCtrlR else { return 0 }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeClick(box.handle)
                    }
                    return 1
                }, rawCtx)
            } else if liveWidgets[handle]?.properties.windowTabs != nil {
                // The button in the strip. What is below it isn't one.
            } else if kind == .group || kind == .tableRow || kind == .contextMenu {
                let count = liveWidgets[handle]?.properties.gestureKind == "tap" ? liveWidgets[handle]?.properties.doubleValue : nil
                tepui_widget_set_tap_count(ptr, Int32(count ?? 1))
                tepui_connect_tap_gesture(ptr, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.withEventLocation(in: box.handle) { box.backend?.handleNativeClick(box.handle) }
                    }
                }, rawCtx)
            }
        } else if kind == .group && liveWidgets[handle]?.properties.gestureKind == "refresh" {
            tepui_detach_key_controller(ptr)
        } else if kind == .group || kind == .tableRow || kind == .contextMenu {
            tepui_disconnect_tap_gesture(ptr)
        }
        syncGestureOrder(of: handle, ptr)
        // Re-sync keyboard shortcut controller if one is attached to this widget.
        if let shortcut = liveWidgets[handle]?.properties.keyboardShortcut {
            syncKeyboardShortcut(for: handle, ptr: ptr, shortcut: shortcut)
        }
        #endif
    }

    public func setBoolChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        boolHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let kind = liveWidgets[handle]?.kind,
              kind == .toggle || kind == .disclosureGroup || kind == .button || kind == .slider,
              let ctx = callbackContexts[handle] else {
            return
        }
        if kind == .slider {
            if handler != nil, boolSignalIDs[handle] == nil {
                boolSignalIDs[handle] = 0
                tepui_slider_connect_held(ptr, { raw, held in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated { box.backend?.handleNativeBoolChange(box.handle, isOn: held != 0) }
                }, Unmanaged.passUnretained(ctx).toOpaque())
            }
            return
        }
        if kind == .button {
            // Stays connected: the handler is replaced while a press is being handled.
            if handler != nil, boolSignalIDs[handle] == nil {
                boolSignalIDs[handle] = tepui_connect_pressed(ptr, { raw, pressed in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated { box.backend?.handleNativeBoolChange(box.handle, isOn: pressed != 0) }
                }, Unmanaged.passUnretained(ctx).toOpaque())
            }
            return
        }
        let toggleStyle = liveWidgets[handle]?.properties.toggleStyleName
        let targetPtr: UnsafeMutablePointer<GtkWidget>
        if kind == .toggle && toggleStyle != "checkbox" && toggleStyle != "button" {
            targetPtr = toggleSwitches[handle] ?? ptr
        } else {
            targetPtr = ptr
        }
        if let oldID = boolSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(targetPtr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            if kind == .toggle {
                let cb: @convention(c) (UnsafeMutableRawPointer?, gboolean) -> Void = { raw, active in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeBoolChange(box.handle, isOn: active != 0)
                    }
                }
                let signalID: gulong
                if toggleStyle == "checkbox" {
                    signalID = tepui_connect_check_button_toggled(targetPtr, cb, rawCtx)
                } else if toggleStyle == "button" {
                    signalID = tepui_connect_toggle_button_toggled(targetPtr, cb, rawCtx)
                } else {
                    signalID = tepui_connect_switch_active(targetPtr, cb, rawCtx)
                }
                boolSignalIDs[handle] = signalID
            } else if kind == .disclosureGroup {
                let signalID = tepui_connect_expander_expanded(targetPtr, { raw, expanded in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeBoolChange(box.handle, isOn: expanded != 0)
                    }
                }, rawCtx)
                boolSignalIDs[handle] = signalID
            }
        }
        #endif
    }

    public func setTextChanged(_ handler: (@MainActor (String) -> Void)?, for handle: WidgetHandle) {
        textHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let kind = liveWidgets[handle]?.kind,
              kind == .textField || kind == .secureField || kind == .searchBar || kind == .textEditor || kind == .text,
              let ctx = callbackContexts[handle] else {
            return
        }
        if kind == .text {
            // The links in it.
            if handler != nil, textSignalIDs[handle] == nil {
                textSignalIDs[handle] = tepui_label_connect_link(ptr, { raw, link in
                    guard let raw, let link = link.map({ String(cString: $0) }) else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated { box.backend?.handleNativeTextChange(box.handle, text: link) }
                }, Unmanaged.passUnretained(ctx).toOpaque())
            }
            return
        }
        if kind == .textEditor {
            let tv = textEditorViews[handle] ?? tepui_text_editor_get_view(ptr) ?? ptr
            if let oldID = textSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_text_view_handler(tv, oldID)
            }
            if handler != nil {
                let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
                let signalID = tepui_connect_text_view_changed(tv, { raw, cStr in
                    guard let raw else { return }
                    let text = cStr.map { String(cString: $0) } ?? ""
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeTextChange(box.handle, text: text)
                    }
                }, rawCtx)
                textSignalIDs[handle] = signalID
            }
            return
        }
        let targetPtr: UnsafeMutablePointer<GtkWidget>
        if kind == .searchBar {
            ensureSearchBarStructure(for: handle, outerBox: ptr)
            targetPtr = searchBarEntries[handle] ?? ptr
        } else {
            targetPtr = ptr
        }
        if let oldID = textSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(targetPtr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let signalID = tepui_connect_editable_changed(targetPtr, { raw, cStr in
                guard let raw else { return }
                let text = cStr.map { String(cString: $0) } ?? ""
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeTextChange(box.handle, text: text)
                }
            }, rawCtx)
            textSignalIDs[handle] = signalID
        }
        #endif
    }

    public func setDoubleChanged(_ handler: (@MainActor (Double) -> Void)?, for handle: WidgetHandle) {
        doubleHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let kind = liveWidgets[handle]?.kind,
              kind == .slider || kind == .stepper || kind == .datePicker,
              let ctx = callbackContexts[handle] else {
            return
        }
        let targetPtr: UnsafeMutablePointer<GtkWidget>
        if kind == .stepper {
            targetPtr = stepperSpins[handle] ?? ptr
        } else {
            targetPtr = ptr
        }
        if let oldID = doubleSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(targetPtr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            if kind == .slider {
                let signalID = tepui_connect_range_changed(targetPtr, { raw, val in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeDoubleChange(box.handle, value: val)
                    }
                }, rawCtx)
                doubleSignalIDs[handle] = signalID
            } else if kind == .stepper {
                let signalID = tepui_connect_spin_changed(targetPtr, { raw, val in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeDoubleChange(box.handle, value: val)
                    }
                }, rawCtx)
                doubleSignalIDs[handle] = signalID
            } else if kind == .datePicker {
                tepui_date_picker_connect_changed(targetPtr, { raw, val in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeDoubleChange(box.handle, value: val)
                    }
                }, rawCtx)
            }
        }
        #endif
    }

    public func setSelectionChanged(_ handler: (@MainActor (Int) -> Void)?, for handle: WidgetHandle) {
        selectionHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let kind = liveWidgets[handle]?.kind,
              kind == .picker || kind == .list,
              let ctx = callbackContexts[handle] else {
            return
        }
        if kind == .picker && (pickerKinds[handle] == "segmented" || pickerKinds[handle] == "inline") {
            return
        }
        let targetPtr = (kind == .picker) ? (pickerControls[handle] ?? ptr) : ((kind == .list) ? (tepui_list_box_unwrap(ptr) ?? ptr) : ptr)
        if let oldID = selectionSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(targetPtr, oldID)
        }
        if kind == .list {
            tepui_list_box_set_selection_mode(ptr, listSelectionMode(handle))
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            if kind == .picker {
                let signalID = tepui_connect_dropdown_selected(targetPtr, { raw, selected in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeSelectionChange(box.handle, index: Int(selected))
                    }
                }, rawCtx)
                selectionSignalIDs[handle] = signalID
            } else if kind == .list {
                let signalID = tepui_connect_list_box_selected(ptr, { raw, idx in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeSelectionChange(box.handle, index: Int(idx))
                    }
                }, rawCtx)
                selectionSignalIDs[handle] = signalID
            }
        }
        #endif
    }

    public func setFocusChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        focusHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              var ptr = nativePointers[handle],
              let ctx = callbackContexts[handle] else { return }
        if liveWidgets[handle]?.kind == .searchBar {
            // Its content is in it too.
            ensureSearchBarStructure(for: handle, outerBox: ptr)
            ptr = searchBarEntries[handle] ?? ptr
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            tepui_attach_focus_controller(ptr, { raw, focused in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeFocusChange(box.handle, isFocused: focused != 0)
                }
            }, rawCtx)
        } else {
            tepui_detach_focus_controller(ptr)
        }
        #endif
    }

    public func setAccessibilityAction(_ handler: (@MainActor (Int, Bool) -> Void)?, for handle: WidgetHandle) {
        accessibilityHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        syncAccessibilityActions(of: handle)
        #endif
    }

    /// The actions that a screen reader lists for the view: their names, and what to call for each.
    func listedAccessibilityActions(of handle: WidgetHandle) -> [(name: String, index: Int, flag: Bool)] {
        var listed: [(name: String, index: Int, flag: Bool)] = []
        for (index, action) in (liveWidgets[handle]?.properties.accessibilityActions ?? []).enumerated() {
            switch action.kind {
            case .default: listed.append(("Activate", index, false))
            case .escape: listed.append(("Dismiss", index, false))
            case .named: listed.append((action.name, index, false))
            case .adjustable: listed += [("Increase", index, true), ("Decrease", index, false)]
            case .scroll: listed += [("Scroll forward", index, true), ("Scroll back", index, false)]
            case .magicTap, .focus: break
            }
        }
        return listed
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func syncAccessibilityActions(of handle: WidgetHandle) {
        guard isLiveDisplayActive, let ptr = nativePointers[handle], let ctx = callbackContexts[handle] else { return }
        let names = listedAccessibilityActions(of: handle).map(\.name)
        guard names != accessibilityActionNames[handle] ?? [] else { return }
        accessibilityActionNames[handle] = names
        let copies = names.map { strdup($0) }
        defer { copies.forEach { free($0) } }
        tepui_accessible_set_actions(ptr, copies.map { UnsafePointer($0) }, Int32(names.count), { raw, place in
            guard let raw else { return }
            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated {
                guard let backend = box.backend else { return }
                let actions = backend.listedAccessibilityActions(of: box.handle)
                guard actions.indices.contains(Int(place)) else { return }
                backend.accessibilityHandlers[box.handle]?(actions[Int(place)].index, actions[Int(place)].flag)
            }
        }, Unmanaged.passUnretained(ctx).toOpaque())
    }
    #endif

    /// Runs an action as a screen reader does, and says whether there is one of that name.
    @discardableResult
    public func performLiveAccessibilityAction(_ name: String, for handle: WidgetHandle) -> Bool {
        #if os(Linux) && canImport(CGTK4Adwaita)
        return tepui_accessible_perform_action(nativePointers[handle], name) != 0
        #else
        return false
        #endif
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func syncGestureOrder(of handle: WidgetHandle, _ ptr: UnsafeMutablePointer<GtkWidget>) {
        guard let descriptor = liveWidgets[handle], descriptor.kind == .group else { return }
        tepui_widget_set_gestures_go_first(ptr, descriptor.properties.gestureGoesFirst == true ? 1 : 0)
    }
    #endif

    public func setLongPress(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle) {
        longPressHandlers[handle] = action
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let ctx = callbackContexts[handle] else { return }
        if action != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            tepui_attach_long_press(ptr, { raw in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeLongPress(box.handle)
                }
            }, { raw, held in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { box.backend?.handleNativeBoolChange(box.handle, isOn: held != 0) }
            }, rawCtx)
        } else {
            tepui_detach_long_press(ptr)
        }
        syncGestureOrder(of: handle, ptr)
        #endif
    }

    public func setKeyPress(_ handler: (@MainActor (KeyPressEvent) -> KeyPressResult)?, for handle: WidgetHandle) {
        keyPressHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let ctx = callbackContexts[handle] else { return }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            tepui_attach_key_controller(ptr, { raw, keyval, state in
                guard let raw else { return 0 }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                return MainActor.assumeIsolated {
                    box.backend?.handleNativeKeyPress(box.handle, keyval: keyval, state: state) == true ? 1 : 0
                }
            }, rawCtx)
        } else if liveWidgets[handle]?.kind != .table {
            tepui_detach_key_controller(ptr)
        }
        #endif
    }

    public func setDropReceived(_ handler: (@MainActor ([String]) -> Bool)?, for handle: WidgetHandle) {
        dropHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive, let ptr = nativePointers[handle] {
            syncDropTarget(for: handle, ptr: ptr)
        }
        #endif
    }

    public func setNativeView(_ nativeView: AnyObject, for handle: WidgetHandle) {
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive, let host = nativePointers[handle], let view = nativeView as? any TepGTKWidget else { return }
        let widget = view.gtkWidget.assumingMemoryBound(to: GtkWidget.self)
        guard gtk_widget_get_parent(widget) == nil else { return }
        // It fills its place, which is only as large as asked for.
        gtk_widget_set_hexpand(widget, 1)
        gtk_widget_set_vexpand(widget, 1)
        gtk_widget_set_hexpand(host, expandsHorizontally(handle) ? 1 : 0)
        gtk_widget_set_vexpand(host, expandsVertically(handle) ? 1 : 0)
        gtk_box_append(UnsafeMutableRawPointer(host).assumingMemoryBound(to: GtkBox.self), widget)
        #endif
    }

    public func setGestureEvent(_ handler: (@MainActor (GestureEvent) -> Void)?, for handle: WidgetHandle) {
        gestureHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let ctx = callbackContexts[handle] else { return }
        let kind = liveWidgets[handle]?.properties.gestureKind
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            if kind == "magnification" {
                tepui_attach_zoom_gesture(ptr, { raw, phase, scale, rotation, startX, startY in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeZoom(
                            box.handle, phase: phase == 0 ? .changed : .ended, scale: scale, rotation: rotation,
                            start: CGPoint(x: startX, y: startY)
                        )
                    }
                }, rawCtx)
            } else if kind == "drag" {
                tepui_attach_drag_gesture(ptr, { raw, phase, startX, startY, offsetX, offsetY in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeDrag(
                            box.handle,
                            phase: phase == 0 ? .changed : .ended,
                            startX: startX,
                            startY: startY,
                            x: startX + offsetX,
                            y: startY + offsetY
                        )
                    }
                }, rawCtx)
            } else if kind == "secondaryDrag" {
                tepui_attach_secondary_drag_gesture(ptr, { raw, phase, startX, startY, offsetX, offsetY in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeDrag(
                            box.handle,
                            phase: phase == 0 ? .changed : .ended,
                            startX: startX,
                            startY: startY,
                            x: startX + offsetX,
                            y: startY + offsetY,
                            button: .secondary,
                            pointerKind: .mouse
                        )
                    }
                }, rawCtx)
            } else if kind == "scrollWheel" {
                tepui_attach_scroll_wheel_controller(ptr, { raw, dx, dy, x, y in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeScrollWheel(box.handle, deltaX: dx, deltaY: dy, x: x, y: y)
                    }
                }, rawCtx)
            }
        } else {
            tepui_detach_drag_gesture(ptr)
            tepui_detach_secondary_drag_gesture(ptr)
            tepui_detach_scroll_wheel_controller(ptr)
            tepui_detach_zoom_gesture(ptr)
        }
        syncGestureOrder(of: handle, ptr)
        #endif
    }

    public func handleNativeDrag(
        _ handle: WidgetHandle,
        phase: GestureEvent.Phase,
        startX: Double,
        startY: Double,
        x: Double,
        y: Double,
        button: GestureEvent.PointerButton = .primary,
        pointerKind: GestureEvent.PointerInputKind = .mouse
    ) {
        gestureHandlers[handle]?(
            GestureEvent(
                kind: .drag,
                phase: phase,
                startX: startX,
                startY: startY,
                x: x,
                y: y,
                button: button,
                pointerKind: pointerKind
            )
        )
    }

    public func handleNativeScrollWheel(_ handle: WidgetHandle, deltaX: Double, deltaY: Double, x: Double = 0, y: Double = 0) {
        gestureHandlers[handle]?(
            GestureEvent(
                kind: .scrollWheel,
                phase: .changed,
                x: x,
                y: y,
                pointerKind: .mouse,
                deltaX: deltaX,
                deltaY: deltaY
            )
        )
    }

    public func handleNativeZoom(
        _ handle: WidgetHandle,
        phase: GestureEvent.Phase,
        scale: Double,
        rotation: Double = 0,
        start: CGPoint = .zero
    ) {
        gestureHandlers[handle]?(
            GestureEvent(kind: .magnification, phase: phase, startX: start.x, startY: start.y, scale: scale, rotation: rotation)
        )
    }

    public func setHoverChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        hoverHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let ctx = callbackContexts[handle] else { return }
        if liveWidgets[handle]?.properties.acceptsDrop == true {
            syncDropTarget(for: handle, ptr: ptr)
        }
        // A view that takes drops wants to know of drags over it, which its drop target tells, not of the mouse alone.
        if handler != nil, liveWidgets[handle]?.properties.acceptsDrop != true {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let properties = liveWidgets[handle]?.properties
            tepui_widget_set_tracks_pointer(ptr, properties?.gestureKind == "hover" && properties?.doubleValue == 1 ? 1 : 0)
            tepui_attach_hover_controller(ptr, { raw, hovering in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.withEventLocation(in: box.handle) {
                        box.backend?.handleNativeHoverChange(box.handle, isHovering: hovering != 0)
                    }
                }
            }, rawCtx)
        } else {
            tepui_detach_hover_controller(ptr)
        }
        #endif
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    /// Shows the root widget in a window while `body` runs, for tests that need layout.
    public func withLiveTestWindow(width: Int32, height: Int32, _ body: () async -> Void) async {
        guard isLiveDisplayActive, let root = currentRoot, let ptr = nativePointers[root],
              let window = tepui_test_window_present(ptr, width, height) else { return }
        // On a busy machine the mouse would else come before the window is on the screen.
        for _ in 0..<500 where tepui_test_frame_count(ptr) < 2 {
            GTK4MainQueueBridge.iteratePendingMainLoopEvents()
            gtk_widget_queue_draw(ptr)
            try? await Task.sleep(for: .milliseconds(5))
        }
        await body()
        tepui_test_window_close(window)
    }

    public func liveHasFocus(_ handle: WidgetHandle) -> Bool {
        tepui_test_is_focus(searchBarEntries[handle] ?? nativePointers[handle]) != 0
    }

    /// Moves the focus as Tab does.
    public func pressLiveTab(in handle: WidgetHandle, backward: Bool = false) {
        tepui_test_tab(nativePointers[handle], backward ? 1 : 0)
    }

    public func focusLiveSearchField(_ handle: WidgetHandle) {
        if let entry = searchBarEntries[handle] { gtk_widget_grab_focus(entry) }
    }

    func focusLive(_ handle: WidgetHandle) { nativePointers[handle].map { _ = gtk_widget_grab_focus($0) } }

    func isLive(_ handle: WidgetHandle, in other: WidgetHandle) -> Bool {
        guard let inner = nativePointers[handle], let outer = nativePointers[other] else { return false }
        return inner == outer || gtk_widget_is_ancestor(inner, outer) != 0
    }

    public func focusLiveText(_ handle: WidgetHandle, at position: Int) {
        if let widget = nativePointers[handle] { tepui_test_focus_text(widget, Int32(position)) }
    }

    /// How often the widget left the screen since the first call.
    public func liveUnmapCount(of handle: WidgetHandle) -> Int {
        nativePointers[handle].map { Int(tepui_test_unmap_count($0)) } ?? 0
    }

    /// How many frames the widget's window has drawn.
    public func liveFrameCount(of handle: WidgetHandle) -> Int {
        Int(tepui_test_frame_count(nativePointers[handle]))
    }

    public func liveSelectionLength(in handle: WidgetHandle) -> Int {
        Int(tepui_test_selection_length(nativePointers[handle]))
    }

    /// Whether the widgets follow one another in the window.
    public func liveIsInOrder(_ handles: [WidgetHandle]) -> Bool {
        zip(handles, handles.dropFirst()).allSatisfy { tepui_test_precedes(nativePointers[$0], nativePointers[$1]) != 0 }
    }

    /// Where the cursor is, if the widget has the focus.
    public func liveFocusedPosition(in handle: WidgetHandle) -> Int? {
        guard let widget = nativePointers[handle] else { return nil }
        let position = tepui_test_focused_position(widget)
        return position < 0 ? nil : Int(position)
    }

    /// How far a scroll view or list is scrolled down.
    /// How much a scroll view's vertical bar shows, for tests.
    func liveBarOpacity(for handle: WidgetHandle) -> Double { tepui_scrolled_window_bar_opacity(nativePointers[handle]) }

    public func liveScrollOffset(for handle: WidgetHandle) -> Double {
        tepui_scrolled_window_get_offset(tableBodies[handle]?.scroller ?? nativePointers[handle])
    }

    /// Whether what the window shows can take any more room.
    var contentStretches: Bool {
        guard let root = currentRoot else { return true }
        return expandsHorizontally(root) || expandsVertically(root)
    }

    /// Where a view is in the root.
    func livePlace(of handle: WidgetHandle) -> CGRect {
        var x = 0.0, y = 0.0, width = 0.0, height = 0.0
        guard let ptr = nativePointers[handle], let root = currentRoot.flatMap({ nativePointers[$0] }),
              tepui_widget_compute_bounds_in(ptr, root, &x, &y, &width, &height) != 0 else { return .zero }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    public func scrollLive(_ handle: WidgetHandle, to offset: Double) {
        tepui_scrolled_window_set_offset(tableBodies[handle]?.scroller ?? nativePointers[handle], offset)
    }

    /// The color, 0xRRGGBB, that a widget shows at a place given as fractions of its size.
    func liveColor(of handle: WidgetHandle, x: Double, y: Double) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        let color = tepui_harness_color_at(ptr, x, y)
        return color < 0 ? nil : Int(color)
    }

    /// How far a text editor is scrolled, how far it can be, and where its cursor's line is in its text.
    func liveTextScroll(of handle: WidgetHandle) -> (value: Double, most: Double, cursor: Double) {
        var place = (value: 0.0, most: 0.0, cursor: 0.0)
        tepui_harness_text_scroll(textWidget(of: handle), &place.value, &place.most, &place.cursor)
        return place
    }

    func setLivePressed(_ handle: WidgetHandle, _ isPressed: Bool) {
        nativePointers[handle].map { tepui_harness_set_pressed($0, isPressed ? 1 : 0) }
    }

    /// The size a widget has in its window.
    public func liveSize(of handle: WidgetHandle) -> CGSize {
        guard let widget = nativePointers[handle] else { return .zero }
        return CGSize(width: Int(gtk_widget_get_width(widget)), height: Int(gtk_widget_get_height(widget)))
    }

    /// How far a widget is from the left edge of its window. Nil if it isn't in one.
    public func liveLeft(of handle: WidgetHandle) -> Double? {
        guard let widget = nativePointers[handle], let root = gtk_widget_get_root(widget) else { return nil }
        var x = 0.0
        return tepui_widget_compute_bounds_in(widget, UnsafeMutablePointer<GtkWidget>(root), &x, nil, nil, nil) != 0 ? x : nil
    }

    public func liveTextFit(of handle: WidgetHandle) -> (scale: Double, isCut: Bool) {
        (tepui_label_get_scale(nativePointers[handle]), tepui_label_is_cut(nativePointers[handle]) != 0)
    }

    public func liveAccessibility(of handle: WidgetHandle) -> (isHeading: Bool, isHidden: Bool) {
        (tepui_accessible_is_heading(nativePointers[handle]) != 0, tepui_accessible_get_hidden(nativePointers[handle]) != 0)
    }

    public func liveNaturalHeight(of handle: WidgetHandle) -> Int {
        var minimum: Int32 = 0, natural: Int32 = 0
        guard let widget = nativePointers[handle] else { return 0 }
        gtk_widget_measure(widget, GTK_ORIENTATION_VERTICAL, -1, &minimum, &natural, nil, nil)
        return Int(natural)
    }

    /// 0 when the start is cut, 1 the middle, 2 the end, -1 when nothing is.
    public func liveTruncation(of handle: WidgetHandle) -> Int { Int(tepui_label_get_truncation(nativePointers[handle])) }

    public func livePresentedDialogHeight(of handle: WidgetHandle) -> Int { Int(tepui_adw_dialog_get_height(presentedDialogs[handle])) }

    public func liveDialogCanClose(of handle: WidgetHandle) -> Bool { tepui_adw_dialog_can_close(presentedDialogs[handle]) != 0 }

    public func liveWheelScrolls(_ handle: WidgetHandle) -> Bool { tepui_test_wheel_scrolls(nativePointers[handle]) != 0 }

    public func liveIsSelectable(_ handle: WidgetHandle) -> Bool { tepui_label_is_selectable(nativePointers[handle]) != 0 }

    public func liveRowHidesSeparator(_ handle: WidgetHandle) -> Bool {
        tepui_list_row_is_separator_hidden(nativePointers[handle]) != 0
    }

    /// Where the center of `handle` is in `ancestor`, and the widgets a click there goes to, from
    /// the innermost out.
    public func livePick(centerOf handle: WidgetHandle, in ancestor: WidgetHandle) -> (point: CGPoint, hit: [WidgetHandle]) {
        var x = 0.0, y = 0.0
        var widget = tepui_test_pick_center(nativePointers[handle], nativePointers[ancestor], &x, &y)
        var hit: [WidgetHandle] = []
        while let current = widget {
            if let found = nativePointers.first(where: { $0.value == current })?.key { hit.append(found) }
            widget = gtk_widget_get_parent(current)
        }
        return (CGPoint(x: x, y: y), hit)
    }
    #endif

    public func scrollIntoView(_ handle: WidgetHandle, anchor: UnitPoint?) {
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive, let ptr = nativePointers[handle] else { return }
        tepui_scroll_into_view(ptr, anchor == nil ? 0 : 1, Double(anchor?.x ?? 0), Double(anchor?.y ?? 0))
        #endif
    }

    // MARK: Lists that build their rows as they scroll into view

    /// What is known about the rows of one long `ForEach`.
    private struct LazyGroup {
        var heights: LazyRowHeights?
        /// Where its first row starts, in the panel.
        var top = 0.0
        var placeholders: Set<WidgetHandle> = []
        /// Whether other rows are on their way because this list asked for them.
        var isWaiting = false
    }

    /// Sections above the view that asked for all their rows, and how high their rows were before.
    private var heightsOfGrowing: [WidgetHandle: Double] = [:]

    public var buildsRowsLazily: Bool { isLiveDisplayActive }
    public var sectionRowsBuiltFirst: Int? { isLiveDisplayActive ? 40 : nil }
    public var showsProgressTitles: Bool { false }
    public var fillsWhenOpened: Bool { isLiveDisplayActive }

    public func setRowsNeeded(_ handler: (@MainActor (Range<Int>) -> Void)?, for handle: WidgetHandle) {
        rowsNeededHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard handler != nil, isLiveDisplayActive, let ptr = nativePointers[handle], let ctx = callbackContexts[handle] else { return }
        tepui_lazy_watch_start(ptr, { raw in
            guard let raw else { return }
            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { box.backend?.requestRows(for: box.handle) }
        }, Unmanaged.passUnretained(ctx).toOpaque())
        #endif
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    /// The placeholders of a group, the built widgets between them, and where they are.
    private struct LazyRowsParts {
        var span: LazyRowsSpan
        var leading: WidgetHandle?
        var trailing: WidgetHandle?
        var built: [WidgetHandle]
        var spacing: Double
    }

    private func lazyParts(around placeholder: WidgetHandle) -> LazyRowsParts? {
        guard let span = liveWidgets[placeholder]?.properties.lazyRows, let parent = parentMap[placeholder],
              let children = childMap[parent], let index = children.firstIndex(of: placeholder) else { return nil }
        let isLeading = span.first < span.builtFirst
        let first = isLeading ? index + 1 : index - span.builtWidgets
        let end = first + span.builtWidgets
        guard first >= 0, end <= children.count else { return nil }
        func other(_ index: Int) -> WidgetHandle? {
            guard children.indices.contains(index),
                  liveWidgets[children[index]]?.properties.lazyRows?.group == span.group else { return nil }
            return children[index]
        }
        return LazyRowsParts(
            span: span,
            leading: isLeading ? placeholder : other(first - 1),
            trailing: isLeading ? other(end) : placeholder,
            built: Array(children[first..<end]),
            spacing: tepui_slot_get_spacing(nativePointers[placeholder])
        )
    }

    private func slotPlace(_ widget: UnsafeMutablePointer<GtkWidget>) -> (top: Double, height: Double)? {
        var top = 0.0, height = 0.0
        return tepui_slot_get_place(widget, &top, &height) != 0 ? (top, height) : nil
    }

    private func slotPlace(_ handle: WidgetHandle) -> (top: Double, height: Double)? {
        nativePointers[handle].flatMap(slotPlace)
    }

    /// What shows of the panel, or of the one that `widget` is laid out in.
    private func lazyViewport(
        _ widget: UnsafeMutablePointer<GtkWidget>?, isPanel: Bool = false
    ) -> (rows: Range<Double>, width: Double)? {
        var top = 0.0, bottom = 0.0, width = 0.0
        let panel = isPanel ? widget : tepui_slot_get_panel(widget)
        guard tepui_panel_get_viewport(panel, &top, &bottom, &width) != 0, bottom > top else { return nil }
        return (top..<bottom, width)
    }

    /// Where built widgets have to start for the topmost one in view to stay where it is; nil if
    /// none is left. Call it before the layout.
    private func startOfBuilt(
        _ built: [UnsafeMutablePointer<GtkWidget>], spacing: Double, viewport: (rows: Range<Double>, width: Double)
    ) -> Double? {
        // Their heights depend on their styles.
        flushSharedCSSProvider()
        var above = 0.0
        for widget in built {
            let place = slotPlace(widget)
            if let place, place.top + place.height > viewport.rows.lowerBound { return place.top - above }
            above += (place?.height ?? tepui_slot_measure(widget, viewport.width)) + spacing
        }
        return nil
    }

    private func updatePlaceholderHeight(_ handle: WidgetHandle, _ span: LazyRowsSpan) {
        let unmeasuredRowHeight = 44.0
        lazyGroups[span.group, default: LazyGroup()].placeholders.insert(handle)
        if lazyGroups[span.group]?.heights?.total != span.total { lazyGroups[span.group]?.heights?.total = span.total }
        let height = lazyGroups[span.group]?.heights?.sum(span.first..<(span.first + span.count))
            ?? Double(span.count) * unmeasuredRowHeight
        let spacing = tepui_slot_get_spacing(nativePointers[handle])
        tepui_lazy_placeholder_set_height(nativePointers[handle], max(0, height - spacing))
    }

    /// Before the next layout: sizes the placeholders so that the topmost row in view, if it is
    /// still there, stays where it is.
    private func settleLazyRows(around placeholder: WidgetHandle) {
        guard let parts = lazyParts(around: placeholder) else { return }
        let group = parts.span.group
        updatePlaceholderHeight(placeholder, parts.span)
        defer { tepui_lazy_queue(nativePointers[placeholder]) }
        guard placeholder == parts.leading ?? parts.trailing, let state = lazyGroups[group], state.isWaiting else { return }
        lazyGroups[group]?.isWaiting = false
        guard var heights = state.heights, let viewport = lazyViewport(nativePointers[placeholder]),
              let top = startOfBuilt(parts.built.compactMap { nativePointers[$0] }, spacing: parts.spacing, viewport: viewport)
        else { return }
        let excess = heights.fitLeading(parts.leading == nil ? 0 : parts.span.builtFirst, to: top - state.top)
        lazyGroups[group]?.heights = heights
        if let leading = parts.leading, let span = liveWidgets[leading]?.properties.lazyRows {
            updatePlaceholderHeight(leading, span)
        }
        // Near the top there may be too little room; then scroll by the difference.
        if abs(excess) >= 0.5 { tepui_scroll_content_by(nativePointers[placeholder], -excess) }
    }

    /// After a layout: remembers the rows' heights, and asks for others if the viewport needs them.
    private func requestRows(for placeholder: WidgetHandle) {
        if let span = liveWidgets[placeholder]?.properties.lazyRows, span.isOfShortSection {
            if tepui_is_near_view(nativePointers[placeholder]) != 0 {
                if let section = parentMap[placeholder], let panel = tepui_slot_get_panel(nativePointers[placeholder]),
                   tepui_bottom_in_scroller(nativePointers[placeholder]) <= 0 {
                    heightsOfGrowing[section] = tepui_measure_at_own_width(panel)
                }
                rowsNeededHandlers[placeholder]?(0..<span.total)
            } else if lazyGroups[span.group]?.heights == nil, let parts = lazyParts(around: placeholder),
                      let row = parts.built.first.flatMap(slotPlace), row.height > 0 {
                // The others are likely as high as the one that is built.
                lazyGroups[span.group, default: LazyGroup()].heights = LazyRowHeights(total: span.total, width: 0, estimate: row.height + parts.spacing)
                updatePlaceholderHeight(placeholder, span)
            }
            return
        }
        guard let parts = lazyParts(around: placeholder), let viewport = lazyViewport(nativePointers[placeholder]),
              let first = parts.built.first.flatMap(slotPlace), let last = parts.built.last.flatMap(slotPlace) else { return }
        let span = parts.span
        let bottom = last.top + last.height + parts.spacing
        guard bottom > first.top, var state = lazyGroups[span.group] else { return }

        let isNew = state.heights.map { abs($0.width - viewport.width) > 1 } ?? true
        var heights = state.heights.flatMap { isNew ? nil : $0 }
            ?? LazyRowHeights(total: span.total, width: viewport.width, estimate: (bottom - first.top) / Double(span.builtCount))
        heights.total = span.total
        // Which widgets make up a row is known when every row has as many.
        if span.builtCount > 0, span.builtWidgets % span.builtCount == 0 {
            let perRow = span.builtWidgets / span.builtCount
            let tops = (0..<span.builtCount).map { slotPlace(parts.built[$0 * perRow])?.top ?? 0 } + [bottom]
            for row in 0..<span.builtCount { heights[span.builtFirst + row] = tops[row + 1] - tops[row] }
        }
        state.heights = heights
        state.top = parts.leading.flatMap(slotPlace)?.top ?? first.top
        lazyGroups[span.group] = state
        if isNew {
            for handle in [parts.leading, parts.trailing].compactMap({ $0 }) {
                if let span = liveWidgets[handle]?.properties.lazyRows { updatePlaceholderHeight(handle, span) }
            }
        }
        let geometry = LazyRowsGeometry(hiddenTop: state.top, builtTop: first.top, builtBottom: bottom, heights: heights)
        guard let needed = geometry.neededRows(in: viewport.rows, span) else { return }
        lazyGroups[span.group]?.isWaiting = true
        rowsNeededHandlers[placeholder]?(needed)
    }
    #endif

    public var reportsPositions: Bool { isLiveDisplayActive }
    public private(set) var eventLocation: CGPoint?

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func withEventLocation<T>(in handle: WidgetHandle, _ body: () -> T) -> T {
        var x = 0.0, y = 0.0
        if tepui_widget_get_event_point(nativePointers[handle], &x, &y) != 0 { eventLocation = CGPoint(x: x, y: y) }
        defer { eventLocation = nil }
        return body()
    }
    #endif

    public func setPositionChanged(_ handler: (@MainActor (CGPoint) -> Void)?, for handle: WidgetHandle) {
        positionHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive, let ptr = nativePointers[handle], let ctx = callbackContexts[handle] else { return }
        if handler == nil {
            if let tick = positionTickIDs.removeValue(forKey: handle) { tepui_widget_remove_geometry_observer(ptr, tick) }
        } else if positionTickIDs[handle] == nil {
            positionTickIDs[handle] = tepui_widget_add_position_observer(ptr, { raw, x, y in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { box.backend?.positionHandlers[box.handle]?(CGPoint(x: x, y: y)) }
            }, Unmanaged.passUnretained(ctx).toOpaque())
        }
        #endif
    }

    public func setGeometryChanged(_ handler: (@MainActor (CGSize) -> Void)?, for handle: WidgetHandle) {
        geometryHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let ctx = callbackContexts[handle] else { return }
        if let oldTick = geometryTickIDs.removeValue(forKey: handle) {
            tepui_widget_remove_geometry_observer(ptr, oldTick)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let tickID = tepui_widget_add_geometry_observer(ptr, { raw, width, height in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeGeometryChanged(box.handle, width: width, height: height)
                }
            }, rawCtx)
            if tickID != 0 {
                geometryTickIDs[handle] = tickID
            }
        }
        #endif
    }

    public func handleNativeGeometryChanged(_ handle: WidgetHandle, width: Double, height: Double) {
        guard width >= 0, height >= 0, (width > 0 || height > 0) else { return }
        // The height here is the view's own, and `ViewThatFits` asks for what it is offered.
        let isProposal = liveWidgets[handle]?.properties.gestureKind == "proposal"
        geometryHandlers[handle]?(CGSize(width: width, height: isProposal ? 0 : height))
    }

    @discardableResult
    public func dispatchDrop(_ items: [String], on handle: WidgetHandle) -> Bool {
        dropHandlers[handle]?(items) ?? false
    }

    public func dispatchHoverChange(_ isHovering: Bool, on handle: WidgetHandle) {
        hoverHandlers[handle]?(isHovering)
    }

    /// Without a display, nothing is laid out.
    public var reportsLaidOutSizes: Bool {
        #if os(Linux) && canImport(CGTK4Adwaita)
        isLiveDisplayActive
        #else
        false
        #endif
    }

    public func measureWidget(_ handle: WidgetHandle, proposal: ProposedViewSize) -> LayoutSize {
        guard let descriptor = liveWidgets[handle] else {
            return .zero
        }
        return DefaultMetricEstimator.estimate(descriptor: descriptor, proposal: proposal)
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    var hasFrames: Bool { showFrame != nil }
    #endif

    /// Asks for the frames of the window. While it isn't on the screen, the core counts the time itself.
    public func wantsFrames(_ show: (@MainActor () -> Void)?) -> Bool {
        #if os(Linux) && canImport(CGTK4Adwaita)
        tepui_frames_stop(frames)
        frames = nil
        showFrame = show
        guard show != nil, isLiveDisplayActive, let root = currentRoot, let ptr = nativePointers[root] else { return false }
        frames = tepui_frames_start(ptr, { raw in
            guard let raw else { return }
            let backend = Unmanaged<GTK4AdwaitaBackend>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { backend.showFrame?() }
        }, Unmanaged.passUnretained(self).toOpaque())
        if frames == nil { showFrame = nil }
        return frames != nil
        #else
        return false
        #endif
    }

    public func scheduleFlush(_ callback: @escaping @MainActor () -> Void) {
        let prev = activeBatchAnimationName
        activeBatchAnimationName = TepAnimationContext.shared.takePendingBatchAnimation()?.name
        #if os(Linux) && canImport(CGTK4Adwaita)
        let prevFlush = isInFlushBatch
        isInFlushBatch = true
        defer {
            activeBatchAnimationName = prev
            isInFlushBatch = prevFlush
            if !isInFlushBatch, !scrolledToPlace.isEmpty {
                let scrolled = scrolledToPlace
                scrolledToPlace = []
                for view in scrolled { placeInScroll(view) }
            }
            if !isInFlushBatch && sharedCSSDirty {
                flushSharedCSSProvider()
            }
        }
        #else
        defer { activeBatchAnimationName = prev }
        #endif
        callback()
    }

    public func descriptor(for handle: WidgetHandle) -> WidgetDescriptor? {
        liveWidgets[handle]
    }

    public func children(of handle: WidgetHandle) -> [WidgetHandle] {
        childMap[handle] ?? []
    }

    public var currentRoot: WidgetHandle? {
        rootHandle
    }

    // MARK: - Live GTK4 Inspection & Testing Helpers (Linux)

    #if os(Linux) && canImport(CGTK4Adwaita)
    public func liveWidgetTypeName(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_widget_get_type_name(ptr))
    }

    public func liveLabelText(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .text else { return nil }
        return String(cString: tepui_label_get_text(ptr))
    }

    public func liveButtonLabel(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .button else { return nil }
        return String(cString: tepui_button_get_label(ptr))
    }

    public func liveSwitchIsActive(for handle: WidgetHandle) -> Bool? {
        guard liveWidgets[handle]?.kind == .toggle else { return nil }
        let style = liveWidgets[handle]?.properties.toggleStyleName
        if style == "checkbox", let ptr = nativePointers[handle] {
            return tepui_check_button_get_active(ptr) != 0
        }
        if style == "button", let ptr = nativePointers[handle] {
            return tepui_toggle_button_get_active(ptr) != 0
        }
        guard let sw = toggleSwitches[handle] ?? nativePointers[handle] else { return nil }
        return tepui_switch_get_active(sw) != 0
    }

    public func liveToggleLabelText(for handle: WidgetHandle) -> String? {
        guard let lbl = toggleLabels[handle] else { return nil }
        return String(cString: tepui_label_get_text(lbl))
    }

    public func liveEntryText(for handle: WidgetHandle) -> String? {
        guard let kind = liveWidgets[handle]?.kind else { return nil }
        if kind == .searchBar, let entry = searchBarEntries[handle] {
            return String(cString: tepui_entry_get_text(entry))
        }
        guard let ptr = nativePointers[handle], kind == .textField || kind == .secureField else { return nil }
        return String(cString: tepui_entry_get_text(ptr))
    }

    /// Emits a real GTK4 `"clicked"` signal on the live `GtkButton`.
    public func emitNativeClick(for handle: WidgetHandle) {
        if let ptr = nativePointers[handle] {
            tepui_simulate_button_click(ptr)
        }
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    /// Has the strip show the tabs that the app says.
    private func syncWindowTabs(of handle: WidgetHandle, ptr: UnsafeMutablePointer<GtkWidget>) {
        guard let tabs = liveWidgets[handle]?.properties.windowTabs, let context = callbackContexts[handle] else { return }
        let strip: UnsafeMutablePointer<GtkWidget>
        if let existing = windowTabStrips[handle] {
            strip = existing
        } else {
            guard let made = tepui_tabs_new(Unmanaged.passUnretained(context).toOpaque(), { raw, wish in
                guard let raw, let wish = wish.map({ String(cString: $0) }) else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { box.backend?.handleWindowTabWish(wish, of: box.handle) }
            }) else { return }
            strip = tepui_ref_sink_widget(made)
            windowTabStrips[handle] = strip
        }
        tepui_tabs_begin(strip)
        for (index, tab) in tabs.tabs.enumerated() {
            tepui_tabs_put(strip, Int32(index), tab.key, tab.title, tab.isClosable ? 1 : 0)
        }
        tepui_tabs_end(strip, tabs.selected, tabs.canAdd ? 1 : 0)
    }

    private func handleWindowTabWish(_ wish: String, of handle: WidgetHandle) {
        if wish == "add" { handleNativeClick(handle) } else { textHandlers[handle]?(wish) }
        // Not while GTK is still at it. If nothing came of the wish the strip goes back.
        Task { @MainActor [weak self] in
            guard let self, let ptr = nativePointers[handle] else { return }
            syncWindowTabs(of: handle, ptr: ptr)
        }
    }

    /// The titles in the strip, with the selected one in brackets, "+" for the button, and how many can't be closed.
    func liveWindowTabs(of handle: WidgetHandle) -> String {
        guard let strip = windowTabStrips[handle] else { return "none" }
        var isSelected: gboolean = 0, canAdd: gboolean = 0
        let titles = (0..<tepui_tabs_count(strip)).map { index in
            let title = String(cString: tepui_tabs_title(strip, index, &isSelected, &canAdd))
            return isSelected != 0 ? "[\(title)]" : title
        }
        return (titles + (canAdd != 0 ? ["+"] : [])).joined(separator: " ") + ", \(tepui_tabs_count_fixed(strip)) fixed"
    }

    enum WindowTabAction { case choose(Int), close(Int), move(Int, to: Int), add }

    func emitWindowTabAction(_ action: WindowTabAction, for handle: WidgetHandle) {
        guard let strip = windowTabStrips[handle] else { return }
        switch action {
        case .choose(let index): tepui_tabs_simulate(strip, 0, Int32(index), 0)
        case .close(let index): tepui_tabs_simulate(strip, 1, Int32(index), 0)
        case .move(let index, let to): tepui_tabs_simulate(strip, 2, Int32(index), Int32(to))
        case .add: tepui_tabs_simulate(strip, 3, 0, 0)
        }
    }
    #endif

    /// Two fingers on a live view that turn to these angles, in radians, and leave.
    public func emitNativeRotation(for handle: WidgetHandle, _ angles: [Double]) {
        guard let ptr = nativePointers[handle] else { return }
        for angle in angles { tepui_simulate_rotation(ptr, angle) }
        tepui_simulate_rotation_end(ptr)
    }

    /// Mutates the live toggle widget as a user interaction (emitting `"notify::active"` / `"toggled"`).
    public func emitNativeSwitchToggle(for handle: WidgetHandle, isOn: Bool) {
        let style = liveWidgets[handle]?.properties.toggleStyleName
        if style == "checkbox", let ptr = nativePointers[handle] {
            tepui_check_button_set_active(ptr, isOn ? 1 : 0)
            return
        }
        if style == "button", let ptr = nativePointers[handle] {
            tepui_toggle_button_set_active(ptr, isOn ? 1 : 0)
            return
        }
        if let sw = toggleSwitches[handle] ?? nativePointers[handle] {
            tepui_switch_set_active(sw, isOn ? 1 : 0)
        }
    }

    /// Mutates the live `GtkEntry` / `GtkSearchEntry` as a user edit (emitting `"changed"`).
    public func emitNativeTextEdit(for handle: WidgetHandle, text: String) {
        if liveWidgets[handle]?.kind == .searchBar, let entry = searchBarEntries[handle] {
            tepui_entry_set_text(entry, text)
            return
        }
        if let ptr = nativePointers[handle] {
            tepui_entry_set_text(ptr, text)
        }
    }

    public func liveDropDownSelected(for handle: WidgetHandle) -> Int? {
        guard liveWidgets[handle]?.kind == .picker,
              let ctrl = pickerControls[handle] ?? nativePointers[handle] else { return nil }
        return Int(tepui_dropdown_get_selected(ctrl))
    }

    public func emitNativeDropDownSelect(for handle: WidgetHandle, index: Int) {
        if liveWidgets[handle]?.kind == .picker,
           let ctrl = pickerControls[handle] ?? nativePointers[handle] {
            tepui_dropdown_set_selected(ctrl, guint(max(0, index)))
        }
    }

    public func livePickerControlTypeName(for handle: WidgetHandle) -> String? {
        guard liveWidgets[handle]?.kind == .picker,
              let ctrl = pickerControls[handle] ?? nativePointers[handle] else { return nil }
        return String(cString: tepui_widget_get_type_name(ctrl))
    }

    public func liveTabViewInnerTypeName(for handle: WidgetHandle) -> String? {
        guard let switcher = tabSwitcherBoxes[handle] else { return nil }
        return String(cString: tepui_tab_bar_inner_type(switcher))
    }

    public func livePreferencesGroupTitle(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .section else { return nil }
        return String(cString: tepui_preferences_group_get_title(ptr))
    }

    public func liveInspectorShown(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .inspector else { return nil }
        return tepui_inspector_get_show_sidebar(ptr) != 0
    }

    public func liveDatePickerButtonLabel(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .datePicker else { return nil }
        return String(cString: tepui_date_picker_get_button_label(ptr))
    }

    public func livePasswordHasPeekIcon(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .secureField else { return nil }
        return tepui_password_entry_has_peek_icon(ptr) != 0
    }

    public func liveProgressFraction(for handle: WidgetHandle) -> Double? {
        guard let ptr = nativePointers[handle],
              liveWidgets[handle]?.kind == .progress,
              liveWidgets[handle]?.properties.doubleValue != nil else { return nil }
        return tepui_progress_bar_get_fraction(ptr)
    }

    public func liveLevelBarValue(for handle: WidgetHandle) -> Double? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .gauge else { return nil }
        return tepui_level_bar_get_value(ptr)
    }

    /// Returns `true` when the live GTK4 `TabView` is presenting a left sidebar, `false` for a top tab bar.
    public func liveTabViewIsSidebar(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .tabView else { return nil }
        return tepui_box_is_horizontal(ptr) != 0
    }

    /// The title above a tab in a sidebar, or "".
    func liveTabSectionTitle(for handle: WidgetHandle, at index: Int) -> String {
        String(cString: tepui_sidebar_section_title(tabSwitcherBoxes[handle], Int32(index)))
    }

    /// Whether a search field is a button now.
    func liveSearchIsButton(_ handle: WidgetHandle) -> Bool {
        tepui_search_button(searchBarEntries[handle]).map { tepui_widget_get_visible($0) != 0 } ?? false
    }

    func openLiveSearch(_ handle: WidgetHandle) { if let entry = searchBarEntries[handle] { tepui_search_open(entry) } }

    /// Where the title of a page and its menu are, and whether that menu is open.
    func liveTitle(of stack: WidgetHandle) -> (place: CGRect, isMenuOpen: Bool) {
        var x = 0.0, y = 0.0, width = 0.0, height = 0.0
        guard let title = navStackWindowTitles[stack], let bar = nativePointers[stack],
              tepui_widget_compute_bounds_in(title, bar, &x, &y, &width, &height) != 0 else { return (.zero, false) }
        return (CGRect(x: x, y: y, width: width, height: height), tepui_title_menu_is_open(navStackTitleBoxes[stack]) != 0)
    }

    /// Selects the `index`-th tab of a live `TabView` (`AdwViewStack` or `.navigation-sidebar` `GtkListBox`).
    public func emitNativeTabSelect(for handle: WidgetHandle, index: Int) {
        guard let switcher = tabSwitcherBoxes[handle] else { return }
        tepui_tab_bar_select_index(switcher, Int32(index))
    }

    public func liveImageHasTexture(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .image else { return false }
        return tepui_picture_has_paintable(ptr) != 0
    }

    public func liveImageContentFit(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .image else { return nil }
        switch tepui_picture_get_content_fit(ptr) {
        case 0: return "contain"
        case 1: return "cover"
        case 2: return "fill"
        case 3: return "own"
        default: return nil
        }
    }

    public func liveScrollAllowsHorizontal(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .scrollView else { return false }
        return tepui_scrolled_window_allows_horizontal(ptr) != 0
    }

    public func liveWidgetHExpand(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_widget_get_hexpand(ptr) != 0
    }

    /// Emits a real GTK4 `GtkGestureClick` `"released"` signal on an `.onTapGesture` host.
    public func emitNativeTapGesture(for handle: WidgetHandle) {
        if let ptr = nativePointers[handle] {
            tepui_simulate_tap_gesture(ptr)
        }
    }

    public func emitNativePointerMotion(for handle: WidgetHandle, at point: CGPoint) {
        tepui_simulate_pointer_motion(nativePointers[handle], point.x, point.y)
    }

    /// Emits the `press`th release in a row at a place in the widget.
    public func emitNativeTapGesture(for handle: WidgetHandle, press: Int, at point: CGPoint) {
        guard let ptr = nativePointers[handle] else { return }
        tepui_simulate_tap_gesture_at(ptr, Int32(press), point.x, point.y)
    }

    /// Returns the number of top-level command menus mounted in the horizontal GTK4 menu bar
    /// for a `.commands`-hosting root `VStack`, or `nil` if the widget is not a command host.
    public func liveCommandMenuBarCount(for handle: WidgetHandle) -> Int? {
        guard let barBox = commandMenuBarBoxes[handle] else { return nil }
        return Int(tepui_box_child_count(barBox))
    }

    /// Returns `true` when the `.commands` bar for `handle` is laid out horizontally.
    public func liveCommandMenuBarIsHorizontal(for handle: WidgetHandle) -> Bool? {
        guard let barBox = commandMenuBarBoxes[handle] else { return nil }
        return tepui_box_is_horizontal(barBox) != 0
    }

    /// Returns the number of rendered column headers for a live GTK4 `Table`, or `nil` if unset.
    public func liveTableHeaderCount(for handle: WidgetHandle) -> Int? {
        guard let headerBox = tableHeaderBoxes[handle] else { return nil }
        return Int(tepui_box_child_count(headerBox))
    }

    /// Returns the horizontal `xalign` (0.0 leading, 0.5 center, 1.0 trailing) of a live `GtkLabel`.
    public func liveLabelXAlign(for handle: WidgetHandle) -> Float? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .text else { return nil }
        return tepui_label_get_xalign(ptr)
    }

    /// Returns the explicit width size request of a live GTK4 widget, or `-1` if flexible.
    public func liveWidgetWidthRequest(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        return Int(tepui_widget_get_width_request(ptr))
    }

    /// Returns `true` when the live GTK4 widget is attached to a parent in the GTK widget tree.
    public func liveWidgetHasNativeParent(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_widget_has_parent(ptr) != 0
    }

    /// Returns the number of live children (base + overlays) attached to a `GtkOverlay` (`ZStack`).
    public func liveOverlayChildCount(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .zStack else { return nil }
        return Int(tepui_overlay_child_count(ptr))
    }

    /// Returns the live `GtkSearchEntry` placeholder text for a `.searchBar` widget.
    public func liveSearchPlaceholder(for handle: WidgetHandle) -> String? {
        guard let entry = searchBarEntries[handle] else { return nil }
        return String(cString: tepui_search_entry_get_placeholder(entry))
    }

    /// Returns the number of live content children attached beneath the `GtkSearchEntry` of a `.searchBar`.
    public func liveSearchContentChildCount(for handle: WidgetHandle) -> Int? {
        guard let contentBox = searchBarContentBoxes[handle] else { return nil }
        return Int(tepui_box_child_count(contentBox))
    }

    /// Returns the type name of the inner search entry for a `.searchBar`.
    public func liveSearchEntryTypeName(for handle: WidgetHandle) -> String? {
        guard let entry = searchBarEntries[handle] else { return nil }
        return String(cString: tepui_widget_get_type_name(entry))
    }

    /// Returns whether the top horizontal toolbar (`AdwHeaderBar` or hoisted ancestor headerbar) is visible for a `.toolbar`.
    public func liveToolbarHasTopBar(for handle: WidgetHandle) -> Bool? {
        if let host = hoistedToolbarHost[handle] {
            if let navHB = navStackHeaderBars[host] {
                return tepui_widget_get_visible(navHB) != 0
            }
            if liveWidgets[host]?.kind == .navigationSplitView {
                return true
            }
        }
        guard let topBar = toolbarTopBars[handle] else { return nil }
        return tepui_widget_get_visible(topBar) != 0
    }

    /// Returns the child counts in the leading, principal, and trailing slots of a `.toolbar`.
    public func liveToolbarTopSlotCounts(for handle: WidgetHandle) -> (leading: Int, principal: Int, trailing: Int)? {
        guard let leading = toolbarLeadingBoxes[handle],
              let principal = toolbarPrincipalBoxes[handle],
              let trailing = toolbarTrailingBoxes[handle] else { return nil }
        return (
            leading: Int(tepui_box_child_count(leading)),
            principal: Int(tepui_box_child_count(principal)),
            trailing: Int(tepui_box_child_count(trailing))
        )
    }

    /// Returns the count of visible items in a `.toolbar`'s bottom horizontal bar (0 when hidden).
    public func liveToolbarBottomCount(for handle: WidgetHandle) -> Int? {
        guard let bottomBar = toolbarBottomBars[handle] else { return nil }
        guard tepui_widget_get_visible(bottomBar) != 0 else { return 0 }
        return Int(tepui_box_child_count(bottomBar))
    }

    /// Returns `true` when a `.toolbar`'s bottom bar is laid out horizontally.
    public func liveToolbarBottomIsHorizontal(for handle: WidgetHandle) -> Bool? {
        guard let bottomBar = toolbarBottomBars[handle] else { return nil }
        return tepui_box_is_horizontal(bottomBar) != 0
    }

    /// Returns the title currently displayed in a `.navigationStack`'s `AdwHeaderBar` (`AdwWindowTitle`).
    public func liveNavStackTitle(for handle: WidgetHandle) -> String? {
        guard let wt = navStackWindowTitles[handle] else { return nil }
        return String(cString: tepui_window_title_get_title(wt))
    }

    /// Returns whether a `.navigationStack`'s inline `AdwHeaderBar` is visible.
    public func liveNavStackHeaderVisible(for handle: WidgetHandle) -> Bool? {
        guard let hb = navStackHeaderBars[handle] else { return nil }
        return tepui_widget_get_visible(hb) != 0
    }

    /// Returns whether a `.navigationStack`'s Back button is visible.
    public func liveNavStackBackButtonVisible(for handle: WidgetHandle) -> Bool? {
        guard let btn = navStackBackButtons[handle] else { return nil }
        return tepui_widget_get_visible(btn) != 0
    }

    /// Clicks the live Back button in a `.navigationStack`'s inline `AdwHeaderBar`.
    public func emitNativeNavStackBack(for handle: WidgetHandle) {
        if let btn = navStackBackButtons[handle] {
            tepui_simulate_button_click(btn)
        }
    }

    /// Returns the configured title on an `AdwStatusPage` (`ContentUnavailableView`).
    public func liveStatusPageTitle(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .contentUnavailable else { return nil }
        return String(cString: tepui_status_page_get_title(ptr))
    }

    /// Returns `true` when an `AdwStatusPage` has custom child views attached via `adw_status_page_set_child`.
    public func liveStatusPageHasCustomChild(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .contentUnavailable else { return nil }
        return tepui_status_page_get_child(ptr) != nil
    }

    /// Returns the sidebar page title of a live `AdwNavigationSplitView`.
    public func liveSplitViewSidebarTitle(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .navigationSplitView else { return nil }
        return String(cString: tepui_split_view_get_sidebar_title(ptr))
    }

    /// Returns the content/detail page title of a live `AdwNavigationSplitView`.
    public func liveSplitViewContentTitle(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .navigationSplitView else { return nil }
        return String(cString: tepui_split_view_get_content_title(ptr))
    }

    /// Returns the number of inline GTK children inside a presentation/box host (excluding attached popovers).
    public func liveHostInlineChildCount(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        return Int(tepui_box_child_count(ptr))
    }

    /// Returns the GTK/libadwaita GObject type name of the active modal dialog or popover for a presentation host.
    public func livePresentationTypeName(for handle: WidgetHandle) -> String? {
        if let dialog = presentedDialogs[handle] {
            return String(cString: tepui_widget_get_type_name(dialog))
        }
        if let pop = presentedPopovers[handle] {
            return String(cString: tepui_widget_get_type_name(pop))
        }
        return nil
    }

    /// Returns `true` when a `.sheet`, `.alert`, or `.confirmationDialog` currently has an active `AdwDialog` / `AdwAlertDialog`.
    public func livePresentationIsDialogOpen(for handle: WidgetHandle) -> Bool {
        presentedDialogs[handle] != nil
    }

    /// Returns the heading of an active `AdwAlertDialog`.
    public func liveAlertHeading(for handle: WidgetHandle) -> String? {
        guard let dialog = presentedDialogs[handle] else { return nil }
        return String(cString: tepui_adw_alert_dialog_get_heading(dialog))
    }

    /// Returns the body text of an active `AdwAlertDialog`.
    public func liveAlertBody(for handle: WidgetHandle) -> String? {
        guard let dialog = presentedDialogs[handle] else { return nil }
        return String(cString: tepui_adw_alert_dialog_get_body(dialog))
    }

    /// Returns the ordered button labels of an active `AdwAlertDialog` (cancel first, destructive last).
    public func liveAlertResponseLabels(for handle: WidgetHandle) -> [String] {
        (presentedAlertOrderedLabels[handle] ?? []).map(\.label)
    }

    /// Returns the default response ID of an active `AdwAlertDialog` (empty if none).
    public func liveAlertDefaultResponse(for handle: WidgetHandle) -> String? {
        guard let dialog = presentedDialogs[handle] else { return nil }
        return String(cString: tepui_adw_alert_dialog_get_default_response(dialog))
    }

    /// Whether a control is in an alert that is open.
    public func liveAlertShows(_ control: WidgetHandle, in handle: WidgetHandle) -> Bool {
        guard let dialog = presentedDialogs[handle], let widget = nativePointers[control] else { return false }
        return tepui_adw_alert_dialog_shows(dialog, widget) != 0
    }

    public func liveAlertButtonIsEnabled(_ label: String, in handle: WidgetHandle) -> Bool? {
        guard let dialog = presentedDialogs[handle],
              let entry = presentedAlertOrderedLabels[handle]?.first(where: { $0.label == label }) else { return nil }
        return tepui_adw_alert_dialog_response_is_enabled(dialog, entry.id) != 0
    }

    /// Simulates choosing a named action button on an active `AdwAlertDialog` / confirmation dialog.
    public func emitNativeAlertChoice(for handle: WidgetHandle, label: String) {
        guard let dialog = presentedDialogs[handle],
              let entry = presentedAlertOrderedLabels[handle]?.first(where: { $0.label == label }) else {
            return
        }
        tepui_adw_alert_dialog_emit_response(dialog, entry.id)
    }

    /// Simulates pressing Escape on an active `AdwAlertDialog` (dismisses without firing action buttons).
    public func emitNativeAlertEscape(for handle: WidgetHandle) {
        guard let dialog = presentedDialogs[handle] else { return }
        tepui_adw_alert_dialog_emit_response(dialog, "__tepui_escape__")
    }

    /// Simulates native user dismissal (Escape / close) of an active `AdwDialog` (`.sheet`).
    public func emitNativeDialogClose(for handle: WidgetHandle) {
        guard let dialog = presentedDialogs[handle] else { return }
        tepui_adw_dialog_simulate_close(dialog)
        if let stillOpen = presentedDialogs[handle],
           let hostPtr = nativePointers[handle],
           tepui_widget_has_realized_root(hostPtr) == 0 {
            // Headless libadwaita 1.5 floating dialogs (no realized parent window) do not run a
            // frame clock; force-close and fire the native close callback synchronously.
            tepui_adw_dialog_force_close(stillOpen)
            if presentedDialogs[handle] != nil {
                finishNativePresentationClosed(handle)
            }
        }
    }

    /// Returns whether a `.popover` or `.contextMenu`'s `GtkPopover` is currently visible.
    /// A key goes down in a field with suggestions or in them, whichever has the focus.
    func pressLiveSuggestionKey(_ keyval: Int32, for handle: WidgetHandle) -> Bool {
        tepui_test_suggestion_key(presentedPopovers[handle], guint(keyval)) != 0
    }

    public func livePopoverIsVisible(for handle: WidgetHandle) -> Bool? {
        guard let pop = presentedPopovers[handle] else { return nil }
        return tepui_popover_is_open(pop) != 0
    }

    /// Returns whether a `.popover` or `.contextMenu`'s `GtkPopover` currently has a child attached.
    public func livePopoverHasChild(for handle: WidgetHandle) -> Bool? {
        guard let pop = presentedPopovers[handle] else { return nil }
        return tepui_popover_get_child(pop) != nil
    }

    /// Simulates light-dismissing an open `GtkPopover` (`.popover`).
    public func emitNativePopoverDismiss(for handle: WidgetHandle) {
        guard let pop = presentedPopovers[handle] else { return }
        tepui_popover_simulate_close(pop)
    }

    /// Simulates right-clicking a `.contextMenu` host widget to open its `GtkPopover`.
    public func emitNativeContextMenuOpen(for handle: WidgetHandle) {
        guard let ptr = nativePointers[handle] else { return }
        tepui_simulate_context_menu_open(ptr)
    }

    /// The pointer comes over a row with swipe actions.
    func emitNativePointerEnter(for handle: WidgetHandle) { tepui_test_swipe_enter(nativePointers[handle]) }

    func isMappedLive(_ handle: WidgetHandle) -> Bool { nativePointers[handle].map { gtk_widget_get_mapped($0) != 0 } ?? false }

    // MARK: - Layout, Grid, Table, Accessibility, Controls & Motion Inspection Helpers

    public func liveWidgetVExpand(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_widget_get_vexpand(ptr) != 0
    }

    public func liveWidgetHeightRequest(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        return Int(tepui_widget_get_height_request(ptr))
    }

    public func liveWidgetHAlignCode(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        return Int(tepui_widget_get_halign_code(ptr))
    }

    public func liveWidgetVAlignCode(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        return Int(tepui_widget_get_valign_code(ptr))
    }

    public func liveWidgetOverflowHidden(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle] else { return nil }
        return tepui_widget_get_overflow_hidden(ptr) != 0
    }

    public func liveWidgetHasCSSClass(_ name: String, for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        if tepui_widget_has_css_class_named(ptr, name) != 0 { return true }
        // A List's style classes sit on the GtkListBox inside its scroller.
        guard descriptor(for: handle)?.kind == .list, let list = tepui_list_box_unwrap(ptr) else { return false }
        return tepui_widget_has_css_class_named(list, name) != 0
    }

    public func liveWidgetIsVisible(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_widget_is_visible_live(ptr) != 0
    }

    public func liveWidgetIsMapped(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_widget_is_mapped_live(ptr) != 0
    }

    public func liveNativePointer(for handle: WidgetHandle) -> UnsafeMutablePointer<GtkWidget>? {
        nativePointers[handle]
    }

    public func liveLabelWrap(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .text else { return nil }
        return tepui_label_get_wrap(ptr) != 0
    }

    public func liveLabelLines(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .text else { return nil }
        return Int(tepui_label_get_lines(ptr))
    }

    public func liveGridChildCount(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle] else { return nil }
        return Int(tepui_grid_child_count(ptr))
    }

    public func liveGridQueryChild(
        _ childHandle: WidgetHandle,
        in gridHandle: WidgetHandle
    ) -> (col: Int, row: Int, width: Int, height: Int)? {
        guard let gridPtr = nativePointers[gridHandle],
              let childPtr = nativePointers[childHandle] else { return nil }
        var col: Int32 = 0
        var row: Int32 = 0
        var w: Int32 = 0
        var h: Int32 = 0
        guard tepui_grid_query_child_pos(gridPtr, childPtr, &col, &row, &w, &h) != 0 else { return nil }
        return (Int(col), Int(row), Int(w), Int(h))
    }

    public func liveAccessibilityLabel(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_accessible_get_label(ptr))
    }

    public func liveAccessibilityDescription(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_accessible_get_description(ptr))
    }

    public func liveAccessibilityValue(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_accessible_get_value_text(ptr))
    }

    public func liveAccessibilityHidden(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle] else { return nil }
        return tepui_accessible_get_hidden(ptr) != 0
    }

    public func liveAccessibilityIdentifier(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_widget_get_name_str(ptr))
    }

    public func livePickerChildCount(for handle: WidgetHandle) -> Int? {
        guard liveWidgets[handle]?.kind == .picker,
              let ctrl = pickerControls[handle] ?? nativePointers[handle] else { return nil }
        if pickerKinds[handle] == "segmented" {
            return Int(tepui_toggle_group_get_count(ctrl))
        }
        return Int(tepui_box_child_count(ctrl))
    }

    public func emitNativePickerOptionSelect(for handle: WidgetHandle, index: Int) {
        guard liveWidgets[handle]?.kind == .picker,
              let ctrl = pickerControls[handle] ?? nativePointers[handle] else { return }
        if pickerKinds[handle] == "segmented" {
            tepui_toggle_group_set_active(ctrl, Int32(index))
        } else if pickerKinds[handle] == "inline" {
            if let child = tepui_box_nth_child(ctrl, Int32(index)) {
                tepui_simulate_toggle_active(child)
            }
        } else {
            tepui_dropdown_set_selected(ctrl, guint(max(0, index)))
        }
    }

    /// For tests: puts text where the cursor of an editor is, as typing does.
    private func styleField(_ field: UnsafeMutablePointer<GtkWidget>, _ style: String?) {
        for (name, isSet) in [("flat", style == "plain"), ("tepui-capsule-field", style == "capsule")] {
            if isSet { tepui_widget_add_css_class(field, name) } else { tepui_widget_remove_css_class(field, name) }
        }
    }

    func liveTypeText(_ text: String, into handle: WidgetHandle) {
        guard let view = textEditorViews[handle] else { return }
        tepui_text_view_type(view, text)
    }

    public func liveTextEditorText(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .textEditor else { return nil }
        let tv = textEditorViews[handle] ?? tepui_text_editor_get_view(ptr) ?? ptr
        guard let dup = tepui_text_view_dup_text(tv) else { return nil }
        let result = String(cString: dup)
        g_free(dup)
        return result
    }

    public func emitNativeTextEditorEdit(for handle: WidgetHandle, text: String) {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .textEditor else { return }
        let tv = textEditorViews[handle] ?? tepui_text_editor_get_view(ptr) ?? ptr
        tepui_text_view_set_text(tv, text)
    }

    public func liveStepperValue(for handle: WidgetHandle) -> Double? {
        guard liveWidgets[handle]?.kind == .stepper,
              let spin = stepperSpins[handle] ?? nativePointers[handle] else { return nil }
        return tepui_spin_button_get_value(spin)
    }

    public func emitNativeStepperValue(for handle: WidgetHandle, value: Double) {
        guard liveWidgets[handle]?.kind == .stepper,
              let spin = stepperSpins[handle] ?? nativePointers[handle] else { return }
        tepui_spin_button_set_value(spin, value)
    }

    public func liveDisclosureExpanded(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .disclosureGroup else { return nil }
        return tepui_expander_get_expanded(ptr) != 0
    }

    public func emitNativeDisclosureToggle(for handle: WidgetHandle, expanded: Bool) {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .disclosureGroup else { return }
        tepui_expander_set_expanded(ptr, expanded ? 1 : 0)
    }

    public func liveSplitViewCollapsed(for handle: WidgetHandle) -> Bool? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .navigationSplitView else { return nil }
        return tepui_split_view_get_collapsed(ptr) != 0
    }

    public func emitNativeListSelect(for handle: WidgetHandle, index: Int) {
        guard let ptr = nativePointers[handle], [.list, .section].contains(liveWidgets[handle]?.kind) else { return }
        tepui_list_box_select_index(ptr, Int32(index))
    }

    /// Selects and unselects rows of a list with a `Set` selection, or of a section in one, as clicks
    /// do with Control held (`adding`) and without.
    public func emitNativeRowsSelect(for handle: WidgetHandle, _ rows: [Int: Bool], adding: Bool) {
        guard let ptr = nativePointers[handle], let list = listAround(handle) else { return }
        isApplyingProperties = true
        for (index, isSelected) in rows { tepui_list_box_set_row_selected(ptr, Int32(index), isSelected ? 1 : 0) }
        isApplyingProperties = false
        changeSelectedRows(of: list, in: handle, adding: adding)
    }

    /// Presses End (1) or Home (-1) in a list, or a page key that many times.
    func moveLiveCursor(in handle: WidgetHandle, pages: Bool, _ count: Int) {
        tepui_test_move_cursor(nativePointers[handle], pages ? 1 : 0, Int32(count))
    }

    /// The text of the row of a list that has the focus.
    func liveFocusedRowText(in handle: WidgetHandle) -> String? {
        var isUnbuilt: gboolean = 0
        let index = Int(tepui_test_focused_row(nativePointers[handle], &isUnbuilt))
        guard isUnbuilt == 0, let row = childMap[handle], row.indices.contains(index) else { return nil }
        return liveWidgets[row[index]]?.properties.text
    }

    public func liveSelectedRows(of handle: WidgetHandle) -> [Int] {
        (0..<(childMap[handle]?.count ?? 0)).filter { tepui_list_box_is_row_selected(nativePointers[handle], Int32($0)) != 0 }
    }

    /// Which row a list, or a section in one, shows as selected.
    public func liveSelectedRow(of handle: WidgetHandle) -> Int? {
        let index = Int(tepui_list_box_selected_index(nativePointers[handle]))
        return index < 0 ? nil : index
    }

    public func liveTableHeaderButtonLabels(for handle: WidgetHandle) -> [String] {
        guard let headerBox = tableHeaderBoxes[handle] else { return [] }
        let count = Int(tepui_box_child_count(headerBox))
        var labels: [String] = []
        for i in 0..<count {
            if let child = tepui_box_nth_child(headerBox, Int32(i)) {
                let typeName = String(cString: tepui_widget_get_type_name(child))
                if typeName == "GtkButton" {
                    labels.append(String(cString: tepui_button_get_label(child)))
                }
            }
        }
        return labels
    }

    public func emitNativeTableHeaderSort(for handle: WidgetHandle, columnIndex: Int) {
        guard let headerBox = tableHeaderBoxes[handle],
              let btn = tepui_box_nth_child(headerBox, Int32(columnIndex)) else { return }
        tepui_simulate_button_click(btn)
    }

    public func emitNativeTableRowClick(for rowHandle: WidgetHandle) {
        guard let ptr = nativePointers[rowHandle] else { return }
        tepui_simulate_tap_gesture(ptr)
    }

    public func liveTableRowHasSelectedStyle(for rowHandle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[rowHandle] else { return false }
        return tepui_widget_has_css_class_named(ptr, "accent") != 0
    }

    public func emitNativeTableColumnToggle(for handle: WidgetHandle, columnID: String) {
        handleNativeTextChange(handle, text: "column:\(columnID)")
    }

    public func emitNativeTableKeyPress(for handle: WidgetHandle, keyval: UInt32) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_simulate_key_press(ptr, keyval, 0) != 0
    }

    public func liveShortcutAccel(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_get_shortcut_accel(ptr))
    }

    public func liveDragPayload(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle] else { return nil }
        return String(cString: tepui_get_drag_payload(ptr))
    }

    public func liveHasDropTarget(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_has_drop_target(ptr) != 0
    }

    public func emitNativeLongPress(for handle: WidgetHandle) {
        guard let ptr = nativePointers[handle] else { return }
        tepui_simulate_long_press(ptr)
    }

    public func emitNativeKeyPress(for handle: WidgetHandle, keyval: UInt32, state: UInt32 = 0) -> Bool {
        guard let ptr = nativePointers[handle] else { return false }
        return tepui_simulate_key_press(ptr, keyval, state) != 0
    }

    /// A key goes down or up in the widget's window.
    func emitWindowKey(_ keyval: UInt32, isDown: Bool, in handle: WidgetHandle) {
        guard let ptr = nativePointers[handle] else { return }
        if let root = tepui_widget_root(ptr) { Self.watchModifierKeys(in: root) }
        tepui_simulate_window_key(ptr, keyval, keyval & 0xFF, isDown ? 1 : 0)
    }

    /// Presses Return in a search field.
    func emitSearchSubmit(for handle: WidgetHandle) { tepui_entry_emit_activate(searchBarEntries[handle]) }

    /// Holds these modifier keys in the window of a widget.
    func emitHeldModifiers(state: UInt32, around handle: WidgetHandle) {
        guard let ptr = nativePointers[handle] else { return }
        if let root = tepui_widget_root(ptr) { Self.watchModifierKeys(in: root) }
        tepui_window_emit_modifiers(ptr, state)
    }
    #endif

    // MARK: - Signal Handlers

    private func handleNativeClick(_ handle: WidgetHandle) {
        guard !isApplyingProperties else { return }
        // Closing what the button is in can take the button away, and its action with it.
        let action = actions[handle]
        #if os(Linux) && canImport(CGTK4Adwaita)
        if let ptr = nativePointers[handle] {
            tepui_popdown_enclosing_popover(ptr)
        }
        #endif
        action?()
    }

    private func handleNativeBoolChange(_ handle: WidgetHandle, isOn: Bool) {
        guard !isApplyingProperties else { return }
        boolHandlers[handle]?(isOn)
    }

    private func handleNativeTextChange(_ handle: WidgetHandle, text: String) {
        guard !isApplyingProperties else { return }
        textHandlers[handle]?(text)
        #if os(Linux) && canImport(CGTK4Adwaita)
        // The cursor may have moved before the app got the text that it is in.
        toldSelections[handle] = nil
        tellTextSelection(of: handle)
        #endif
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func textWidget(of handle: WidgetHandle) -> UnsafeMutablePointer<GtkWidget>? {
        guard let ptr = searchBarEntries[handle] ?? nativePointers[handle] else { return nil }
        return liveWidgets[handle]?.kind == .textEditor ? textEditorViews[handle] ?? tepui_text_editor_get_view(ptr) ?? ptr : ptr
    }

    private func textInWidget(of handle: WidgetHandle, _ widget: UnsafeMutablePointer<GtkWidget>) -> String.UnicodeScalarView {
        guard liveWidgets[handle]?.kind == .textEditor else { return String(cString: tepui_editable_get_text(widget)).unicodeScalars }
        guard let text = tepui_text_view_dup_text(widget) else { return "".unicodeScalars }
        defer { g_free(text) }
        return String(cString: text).unicodeScalars
    }

    /// GTK counts Unicode scalars, and Swift gets UTF-16 units.
    private func tellTextSelection(of handle: WidgetHandle) {
        guard !isApplyingProperties, let handler = textSelectionHandlers[handle], let widget = textWidget(of: handle) else { return }
        let both = UInt64(tepui_get_text_selection(widget))
        guard toldSelections[handle] != both else { return }
        toldSelections[handle] = both
        let scalars = textInWidget(of: handle, widget)
        func units(_ count: UInt64) -> Int { scalars.prefix(Int(count)).reduce(0) { $0 + ($1.value > 0xFFFF ? 2 : 1) } }
        handler(units(both >> 32)..<max(units(both >> 32), units(both & 0xFFFF_FFFF)))
    }

    private func applyTextSelection(_ offsets: [Int], to handle: WidgetHandle) {
        guard offsets.count == 2, let widget = textWidget(of: handle) else { return }
        let scalars = textInWidget(of: handle, widget)
        func characters(_ units: Int) -> Int32 {
            var left = units, count: Int32 = 0
            for scalar in scalars where left > 0 { left -= scalar.value > 0xFFFF ? 2 : 1; count += 1 }
            return count
        }
        let start = characters(offsets[0]), end = characters(offsets[1])
        let wanted = UInt64(start) << 32 | UInt64(end)
        guard UInt64(tepui_get_text_selection(widget)) != wanted else { return }
        toldSelections[handle] = wanted
        tepui_set_text_selection(widget, start, end)
    }

    /// For tests: selects these characters as a person would.
    func selectLiveText(of handle: WidgetHandle, _ range: Range<Int>) {
        if let widget = textWidget(of: handle) { tepui_set_text_selection(widget, Int32(range.lowerBound), Int32(range.upperBound)) }
    }

    func liveTextSelection(of handle: WidgetHandle) -> Range<Int> {
        let both = UInt64(tepui_get_text_selection(textWidget(of: handle)))
        return Int(both >> 32)..<Int(both & 0xFFFF_FFFF)
    }
    #endif

    public func setTextSelectionChanged(_ handler: (@MainActor (Range<Int>) -> Void)?, for handle: WidgetHandle) {
        textSelectionHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive, handler != nil, let widget = textWidget(of: handle), let ctx = callbackContexts[handle] else { return }
        tepui_watch_text_selection(widget, { raw in
            guard let raw else { return }
            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { box.backend?.tellTextSelection(of: box.handle) }
        }, Unmanaged.passUnretained(ctx).toOpaque())
        #endif
    }

    private func handleNativeDoubleChange(_ handle: WidgetHandle, value: Double) {
        guard !isApplyingProperties else { return }
        doubleHandlers[handle]?(value)
    }

    private func handleNativeSelectionChange(_ handle: WidgetHandle, index: Int) {
        guard !isApplyingProperties else { return }
        #if os(Linux) && canImport(CGTK4Adwaita)
        if index == -1, let list = listAround(handle), liveWidgets[list]?.properties.selectedIndices != nil {
            changeSelectedRows(of: list, in: handle, adding: tepui_extends_selection() != 0)
            return
        }
        #endif
        if liveWidgets[handle]?.kind == .section {
            let rows = (childMap[handle] ?? [])[selectableRows(ofSection: handle)]
            if let list = listAround(handle), rows.indices.contains(rows.startIndex + index),
               let row = liveWidgets[rows[rows.startIndex + index]]?.properties.listRowIndex {
                selectionHandlers[list]?(row)
            } else {
                #if os(Linux) && canImport(CGTK4Adwaita)
                showListSelection(of: handle) // that one can't be selected
                #endif
            }
            return
        }
        guard liveWidgets[handle]?.kind == .list else {
            selectionHandlers[handle]?(index)
            return
        }
        if let children = childMap[handle], children.indices.contains(index),
           let row = liveWidgets[children[index]]?.properties.listRowIndex {
            selectionHandlers[handle]?(row)
            return
        }
        // A placeholder counts for all the rows it stands in for.
        let before = (childMap[handle] ?? []).prefix(index).reduce(0) { $0 + (liveWidgets[$1]?.properties.lazyRows?.count ?? 1) }
        selectionHandlers[handle]?(before)
    }

    /// Where the rows of a section are among its children, if they are selected by their ids.
    private func selectableRows(ofSection section: WidgetHandle) -> Range<Int> {
        let children = childMap[section] ?? []
        guard children.contains(where: { liveWidgets[$0]?.properties.listRowIndex != nil }) else { return 0..<0 }
        let properties = liveWidgets[section]?.properties
        return (properties?.sectionHasHeaderView == true ? 1 : 0)..<(children.count - (properties?.sectionHasFooterView == true ? 1 : 0))
    }

    private func listAround(_ handle: WidgetHandle) -> WidgetHandle? {
        var list: WidgetHandle? = handle
        while let parent = list, liveWidgets[parent]?.kind != .list { list = parentMap[parent] }
        return list
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func listSelectionMode(_ list: WidgetHandle) -> Int32 {
        guard selectionHandlers[list] != nil else { return 0 }
        return liveWidgets[list]?.properties.selectedIndices == nil ? 1 : 2
    }

    /// The rows in a list, or in a section of it, that a `Set` selection can have: where they are in
    /// the list box, what the list calls them, and whether they are selected.
    private func rowsOfMultipleSelection(of list: WidgetHandle, in parent: WidgetHandle) -> [(position: Int32, index: Int, isSelected: Bool)] {
        let children = childMap[parent] ?? []
        let tagged = Set(liveWidgets[list]?.properties.selectedIndices ?? [])
        var first = 0
        var rows: [(position: Int32, index: Int, isSelected: Bool)] = []
        for (position, child) in (parent == list ? children[...] : children[selectableRows(ofSection: parent)]).enumerated() {
            guard let row = liveWidgets[child] else { continue }
            let span = row.properties.lazyRows
            if let index = row.properties.listRowIndex {
                rows.append((Int32(position), index, row.properties.listRowIsSelected == true))
            } else if parent == list, span == nil, row.kind != .section {
                rows.append((Int32(position), first, tagged.contains(first)))
            }
            first += span?.count ?? 1
        }
        return rows
    }

    /// Tells the list what the user changed. Unless they are adding, what is selected elsewhere,
    /// in other sections or in rows that aren't built, no longer is.
    private func changeSelectedRows(of list: WidgetHandle, in parent: WidgetHandle, adding: Bool) {
        guard let change = selectionHandlers[list] else { return }
        let rows = rowsOfMultipleSelection(of: list, in: parent)
        let isShown = rows.map { tepui_list_box_is_row_selected(nativePointers[parent], $0.position) != 0 }
        if !adding { change(-1) }
        for (row, isShown) in zip(rows, isShown) where isShown != (adding && row.isSelected) { change(row.index) }
        // Rows that can't be selected don't stay so.
        showListSelection(of: parent, as: Set(zip(rows, isShown).filter(\.1).map(\.0.position)))
    }

    /// Marks the selected rows of a list with a `Set` selection, and of its sections.
    private func showMultipleSelection(of list: WidgetHandle, in parent: WidgetHandle, as shown: Set<Int32>?) {
        guard tepui_list_box_unwrap(nativePointers[parent]) != nil else { return }
        let wasApplying = isApplyingProperties
        isApplyingProperties = true
        defer { isApplyingProperties = wasApplying }
        tepui_list_box_set_selection_mode(nativePointers[parent], listSelectionMode(list))
        let selected = shown ?? Set(rowsOfMultipleSelection(of: list, in: parent).filter(\.isSelected).map(\.position))
        for position in 0..<Int32(childMap[parent]?.count ?? 0) {
            tepui_list_box_set_row_selected(nativePointers[parent], position, selected.contains(position) ? 1 : 0)
        }
        guard parent == list, shown == nil else { return }
        for child in childMap[list] ?? [] where liveWidgets[child]?.kind == .section {
            showMultipleSelection(of: list, in: child, as: nil)
        }
    }

    private func makeSectionRows(_ section: WidgetHandle, _ widget: UnsafeMutablePointer<GtkWidget>) -> UnsafeMutablePointer<GtkWidget>? {
        let rows = tepui_section_make_rows(widget)
        guard let context = callbackContexts[section] else { return rows }
        _ = tepui_connect_list_box_selected(rows, { raw, index in
            guard let raw else { return }
            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { box.backend?.handleNativeSelectionChange(box.handle, index: Int(index)) }
        }, Unmanaged.passUnretained(context).toOpaque())
        return rows
    }

    /// Marks the selected rows of a list or a section: rows that scroll back into view are new.
    private func showListSelection(of list: WidgetHandle, as shown: Set<Int32>? = nil) {
        if let outer = listAround(list), liveWidgets[outer]?.properties.selectedIndices != nil {
            showMultipleSelection(of: outer, in: list, as: shown)
            return
        }
        let children = childMap[list] ?? []
        let hasSections = children.contains { liveWidgets[$0]?.kind == .section }
        if liveWidgets[list]?.kind == .section || (hasSections && selectionHandlers[list] != nil) {
            guard tepui_list_box_unwrap(nativePointers[list]) != nil else { return }
            let wasApplying = isApplyingProperties
            isApplyingProperties = true
            defer { isApplyingProperties = wasApplying }
            let rows = hasSections ? children[...] : children[selectableRows(ofSection: list)]
            if let selected = rows.firstIndex(where: { liveWidgets[$0]?.properties.listRowIsSelected == true }) {
                tepui_list_box_select_index(nativePointers[list], Int32(selected - rows.startIndex))
            } else {
                tepui_list_box_unselect(nativePointers[list])
            }
            return
        }
        guard selectionHandlers[list] != nil, let selected = liveWidgets[list]?.properties.selectedIndex else { return }
        let wasApplying = isApplyingProperties
        isApplyingProperties = true
        defer { isApplyingProperties = wasApplying }
        var first = 0
        for (index, child) in children.enumerated() {
            let span = liveWidgets[child]?.properties.lazyRows
            if first == selected, span == nil {
                tepui_list_box_select_index(nativePointers[list], Int32(index))
                return
            }
            first += span?.count ?? 1
        }
        tepui_list_box_unselect(nativePointers[list])
    }
    #endif

    private func handleNativeFocusChange(_ handle: WidgetHandle, isFocused: Bool) {
        #if os(Linux) && canImport(CGTK4Adwaita)
        if appliedFocus[handle] != nil { appliedFocus[handle] = isFocused }
        #endif
        guard !isApplyingProperties else { return }
        focusHandlers[handle]?(isFocused)
    }

    private func handleNativeHoverChange(_ handle: WidgetHandle, isHovering: Bool) {
        guard !isApplyingProperties else { return }
        hoverHandlers[handle]?(isHovering)
    }

    private func handleNativeLongPress(_ handle: WidgetHandle) {
        guard !isApplyingProperties else { return }
        longPressHandlers[handle]?()
    }

    private func handleNativeDropReceived(_ handle: WidgetHandle, payload: String) -> Bool {
        guard !isApplyingProperties else { return false }
        return dropHandlers[handle]?([payload]) ?? false
    }

    static func modifiers(ofState state: UInt32) -> EventModifiers {
        var mods: EventModifiers = []
        if (state & 1) != 0 { mods.insert(.shift) }
        if (state & 4) != 0 { mods.insert(.control); mods.insert(.command) }
        if (state & 8) != 0 { mods.insert(.option) }
        return mods
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    static func watchModifierKeys(in window: UnsafeMutablePointer<GtkWidget>) {
        tepui_window_watch_modifiers(window) { state in
            MainActor.assumeIsolated { _HeldModifierKeys.shared.keys = GTK4AdwaitaBackend.modifiers(ofState: state) }
        }
    }
    #endif

    private func handleNativeKeyPress(_ handle: WidgetHandle, keyval: UInt32, state: UInt32) -> Bool {
        guard !isApplyingProperties else { return false }
        // TEPUI_KEY_UP and TEPUI_KEY_REPEATS.
        let phase: KeyPressPhases = state & 1 << 31 != 0 ? .up : state & 1 << 30 != 0 ? .repeat : .down
        if liveWidgets[handle]?.kind == .table, phase != .up {
            if handleTableKeyPress(handle, keyval: keyval) {
                return true
            }
        }
        guard let handler = keyPressHandlers[handle] else { return false }
        let key: KeyEquivalent
        let chars: String
        switch keyval {
        case 0xFF0D: key = .return; chars = "\r"
        case 0xFF1B: key = .escape; chars = "\u{1B}"
        case 0xFF09: key = .tab; chars = "\t"
        case 0x0020: key = .space; chars = " "
        case 0xFF08: key = .delete; chars = "\u{7F}"
        case 0xFFFF: key = .deleteForward; chars = ""
        case 0xFF50: key = .home; chars = ""
        case 0xFF57: key = .end; chars = ""
        case 0xFF55: key = .pageUp; chars = ""
        case 0xFF56: key = .pageDown; chars = ""
        case 0xFF52: key = KeyEquivalent("\u{F700}"); chars = ""
        case 0xFF54: key = KeyEquivalent("\u{F701}"); chars = ""
        case 0xFF51: key = KeyEquivalent("\u{F702}"); chars = ""
        case 0xFF53: key = KeyEquivalent("\u{F703}"); chars = ""
        default:
            #if os(Linux) && canImport(CGTK4Adwaita)
            let character = tepui_key_character(keyval)
            #else
            let character = keyval < 0x100 ? keyval : 0
            #endif
            if character != 0, let scalar = UnicodeScalar(character) {
                let ch = Character(scalar)
                key = KeyEquivalent(ch)
                chars = String(ch)
            } else {
                return false
            }
        }
        let event = KeyPressEvent(key: key, characters: chars, modifiers: Self.modifiers(ofState: state), phase: phase)
        return handler(event) == .handled
    }

    private func handleTableKeyPress(_ handle: WidgetHandle, keyval: UInt32) -> Bool {
        guard let props = liveWidgets[handle]?.properties else { return false }
        let total = props.totalRowCount ?? (childMap[handle]?.count ?? 0)
        guard total > 0 else { return false }
        let windowStart = props.visibleRowStart ?? 0
        let windowEnd = props.visibleRowEnd ?? total
        let windowSize = max(1, windowEnd - windowStart)

        // Determine currently selected row index if focused row is unset.
        let currentIdx: Int
        if let focused = tableFocusedRow[handle] {
            currentIdx = min(max(0, focused), total - 1)
        } else if let selectedOffset = (childMap[handle] ?? []).firstIndex(where: { liveWidgets[$0]?.properties.isSelected == true }) {
            currentIdx = min(max(0, windowStart + selectedOffset), total - 1)
        } else {
            currentIdx = -1
        }

        let nextIdx: Int
        switch keyval {
        case 0xFF54: // GDK_KEY_Down
            nextIdx = currentIdx < 0 ? windowStart : min(total - 1, currentIdx + 1)
        case 0xFF52: // GDK_KEY_Up
            nextIdx = currentIdx < 0 ? windowStart : max(0, currentIdx - 1)
        case 0xFF50: // GDK_KEY_Home
            nextIdx = 0
        case 0xFF57: // GDK_KEY_End
            nextIdx = total - 1
        case 0x0020, 0xFF0D: // Space / Return toggles or confirms selection on focused row
            let target = currentIdx < 0 ? windowStart : currentIdx
            tableFocusedRow[handle] = target
            selectionHandlers[handle]?(target)
            return true
        default:
            return false
        }

        tableFocusedRow[handle] = nextIdx
        if nextIdx < windowStart || nextIdx >= windowEnd {
            let newStart = min(max(0, nextIdx - windowSize / 2), max(0, total - windowSize))
            textHandlers[handle]?("window:\(newStart)")
        }
        #if os(Linux) && canImport(CGTK4Adwaita)
        tableBodies[handle]?.target = nextIdx
        showTableTarget(of: handle)
        #endif
        textHandlers[handle]?("select:\(nextIdx)")
        return true
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func shouldFillHorizontallyInVStack(_ handle: WidgetHandle, depth: Int = 0) -> Bool {
        guard depth < 12, let descriptor = liveWidgets[handle] else { return false }
        if descriptor.properties.frame?.maxWidth == .infinity { return true }
        if descriptor.properties.frame?.width != nil || limit(of: handle, .horizontal) > 0 { return false }
        switch descriptor.kind {
        case .progress:
            return isBar(descriptor.properties)
        case .toggle:
            return descriptor.properties.toggleStyleName != "checkbox"
                && descriptor.properties.toggleStyleName != "button"
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
            if let first = childMap[handle]?.first {
                return shouldFillHorizontallyInVStack(first, depth: depth + 1)
            }
            return false
        case .group:
            if descriptor.properties.gestureKind == "geometry" && isCustomLayoutSlot(handle) {
                return false
            }
            if let first = childMap[handle]?.first {
                return shouldFillHorizontallyInVStack(first, depth: depth + 1)
            }
            return false
        case .vStack:
            return (childMap[handle] ?? []).contains {
                liveWidgets[$0]?.kind != .spacer && shouldFillHorizontallyInVStack($0, depth: depth + 1)
            }
        case .spacer, .divider, .textField, .secureField, .textEditor, .searchBar,
             .slider, .gauge, .colorPicker, .list, .table, .tableRow, .scrollView,
             .navigationStack, .navigationSplitView, .toolbar, .tabView,
             .lazyVGrid, .lazyHGrid, .contentUnavailable,
             .hSplitView, .vSplitView, .form, .section, .groupBox, .disclosureGroup,
             .canvas, .window, .color, .shape, .linearGradient, .radialGradient:
            return true
        default:
            return false
        }
    }

    /// What is narrower than its ScrollView is in the middle of it.
    private func placeInScroll(_ handle: WidgetHandle) {
        guard let ptr = nativePointers[handle], let scroll = parentMap[handle].flatMap({ liveWidgets[$0] }), scroll.kind == .scrollView,
              scroll.properties.scrollAxes?.contains(.horizontal) != true, scroll.properties.scrollAlignment == nil else { return }
        let fills = liveWidgets[handle]?.properties.frame?.width == nil && (expandsHorizontally(handle) || shouldFillHorizontallyInVStack(handle))
        stackPlaces[handle] = (fills ? 0 : 2, -1)
        tepui_widget_set_align(ptr, fills ? 0 : 2, -1)
    }

    /// After what is in the ScrollView has changed: it may fill the width now, or no longer.
    private func placeInScroll(around handle: WidgetHandle) {
        var child = handle, hops = 0
        while let parent = parentMap[child], let view = liveWidgets[parent], hops < 96 {
            if view.kind == .scrollView {
                if isInFlushBatch { scrolledToPlace.insert(child) } else { placeInScroll(child) }
                return
            }
            (child, hops) = (parent, hops + 1)
        }
    }

    private func isInsideHorizontalScroll(_ handle: WidgetHandle) -> Bool {
        var current = parentMap[handle]
        var hops = 0
        while let ancestor = current, hops < 16 {
            hops += 1
            if let desc = liveWidgets[ancestor], desc.kind == .scrollView {
                return desc.properties.scrollAxes?.contains(.horizontal) == true
            }
            current = parentMap[ancestor]
        }
        return false
    }

    private func isDirectChildOfVerticalScroll(_ handle: WidgetHandle) -> Bool {
        guard let parent = parentMap[handle],
              let parentDesc = liveWidgets[parent],
              parentDesc.kind == .scrollView else { return false }
        return parentDesc.properties.scrollAxes?.contains(.vertical) ?? true
    }

    private func refreshHorizontalScrollLabelsRecursively(under handle: WidgetHandle, depth: Int = 0) {
        guard depth < 16 else { return }
        if let desc = liveWidgets[handle], desc.kind == .text,
           desc.properties.lineLimit == 1,
           let ptr = nativePointers[handle] {
            tepui_label_set_single_line_no_ellipsize(ptr)
        }
        for child in childMap[handle] ?? [] {
            refreshHorizontalScrollLabelsRecursively(under: child, depth: depth + 1)
        }
    }

    private func isCustomLayoutSlot(_ handle: WidgetHandle) -> Bool {
        guard let parentHandle = parentMap[handle],
              let parentDesc = liveWidgets[parentHandle] else { return false }
        return parentDesc.kind == .zStack && parentDesc.properties.gestureKind == "geometry"
    }

    /// Controls that are as wide as they can be in a row.
    private static let takesRowWidth: Set<WidgetKind> = [.textField, .secureField, .searchBar, .textEditor, .slider, .progress]

    /// Whether a progress view is a bar, which takes the width there is.
    private func isBar(_ progress: WidgetProperties) -> Bool {
        progress.progressViewStyleName == "linear" || (progress.progressViewStyleName != "circular" && progress.doubleValue != nil)
    }

    /// Whether a view of this kind takes all the room that it is offered.
    private func fillsItsRoom(_ kind: WidgetKind?) -> Bool {
        switch kind {
        case .color, .shape, .linearGradient, .radialGradient: true
        default: false
        }
    }

    /// The children that decide a container's size. A background or an overlay doesn't.
    private func sizingChildren(of handle: WidgetHandle) -> [WidgetHandle] {
        let children = childMap[handle] ?? []
        switch liveWidgets[handle]?.properties.stackSizedBy {
        case "first": return Array(children.prefix(1))
        case "last": return Array(children.suffix(1))
        default: return children
        }
    }

    private func holdScroll(of ptr: UnsafeMutablePointer<GtkWidget>, _ properties: WidgetProperties) {
        let start = properties.scrollAnchor, held = properties.scrollSizeAnchor ?? start
        guard let held else { return tepui_scrolled_window_hold(ptr, -1, -1, -1, -1) }
        tepui_scrolled_window_hold(ptr, Double(held.x), Double(held.y), Double(start?.x ?? 0), Double(start?.y ?? 0))
    }

    /// Whether this is the group around a view that takes a fixed ratio of what it is offered.
    private func hasFixedRatio(_ handle: WidgetHandle) -> Bool {
        guard let desc = liveWidgets[handle], desc.kind == .group, desc.properties.gestureKind == "ratio",
              let child = childMap[handle]?.first, let view = liveWidgets[child] else { return false }
        switch view.kind {
        case .canvas: return true
        case .image: return view.properties.isOn == true // resizable
        default: return hasFixedRatio(child) || expandsHorizontally(child) || expandsVertically(child)
        }
    }

    private func syncFixedRatio(of handle: WidgetHandle, ptr: UnsafeMutablePointer<GtkWidget>) {
        guard let desc = liveWidgets[handle], desc.properties.gestureKind == "ratio" else { return }
        let isFixed = hasFixedRatio(handle)
        tepui_ratio_box_set_ratio(ptr, isFixed ? desc.properties.aspectRatio ?? 0 : 0)
        guard isFixed, let child = childMap[handle]?.first, let childPtr = nativePointers[child] else { return }
        if liveWidgets[child]?.kind == .canvas { tepui_drawing_area_set_content_size(childPtr, 0, 0) }
        tepui_widget_set_align(childPtr, 0, 0)
        // Its height follows from its width.
        gtk_widget_set_vexpand(ptr, 0)
        if desc.properties.frame?.width == nil {
            gtk_widget_set_hexpand(ptr, 1)
            if desc.properties.frame == nil { tepui_widget_set_align(ptr, 0, 0) }
        }
    }

/// The width or height that the view's frame limits it to, or 0. Where a view has its ideal size, it has no limit.
    private func limit(of handle: WidgetHandle, _ axis: Axis) -> Int32 {
        guard let descriptor = liveWidgets[handle], let frame = descriptor.properties.frame else { return 0 }
        let props = descriptor.properties, isWidth = axis == .horizontal
        guard isWidth ? frame.width == nil && props.fixedSizeHorizontal != true : frame.height == nil && props.fixedSizeVertical != true,
              let limit = isWidth ? frame.maxWidth : frame.maxHeight, limit.isFinite, limit > 0,
              descriptor.kind != .image, props.gestureKind != "geometry", !hasFixedRatio(handle) else { return 0 }
        var ancestor = parentMap[handle], hops = 0
        while let current = ancestor, hops < 96, let view = liveWidgets[current] {
            if view.kind == .popover || view.kind == .menu { return 0 }
            if view.kind == .scrollView {
                let axes = view.properties.scrollAxes ?? .vertical
                return axes.contains(isWidth ? .horizontal : .vertical) ? 0 : Int32(limit.rounded())
            }
            (ancestor, hops) = (parentMap[current], hops + 1)
        }
        return Int32(limit.rounded())
    }

    private func expandsHorizontally(_ handle: WidgetHandle, depth: Int = 0) -> Bool {
        guard depth < 96, let desc = liveWidgets[handle] else { return false }
        if desc.properties.fixedSizeHorizontal == true { return false }
        if desc.properties.frame?.maxWidth == .infinity { return true }
        if desc.properties.frame?.width != nil || limit(of: handle, .horizontal) > 0 { return false }
        switch desc.kind {
        case .scrollView, .list, .table, .textEditor, .navigationSplitView, .navigationStack, .tabView,
             .textField, .secureField, .searchBar, .slider, .contentUnavailable, .form, .hSplitView, .vSplitView, .canvas:
            return true
        case .group where hasFixedRatio(handle) || desc.properties.windowTabs != nil:
            return true
        case .lazyVGrid:
            return true
        case .progress:
            return isBar(desc.properties)
        case .color, .shape, .linearGradient, .radialGradient:
            return desc.properties.frame?.maxWidth == nil
        case .grid:
            return (childMap[handle] ?? []).contains { liveWidgets[$0]?.kind == .divider || expandsHorizontally($0, depth: depth + 1) }
        case .hStack, .gridRow:
            for child in childMap[handle] ?? [] {
                if liveWidgets[child]?.kind == .spacer || expandsHorizontally(child, depth: depth + 1) {
                    return true
                }
            }
            return false
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu, .swipeActions, .toolbar:
            if let first = childMap[handle]?.first {
                return expandsHorizontally(first, depth: depth + 1)
            }
            return false
        case .zStack, .group, .button, .navigationLink, .vStack:
            if desc.kind == .zStack && desc.properties.gestureKind == "geometry" {
                return false
            }
            if desc.kind == .group && desc.properties.gestureKind == "geometry" && isCustomLayoutSlot(handle) {
                return false
            }
            for child in sizingChildren(of: handle) {
                if expandsHorizontally(child, depth: depth + 1) {
                    return true
                }
            }
            return false
        default:
            return false
        }
    }

    /// Whether a `Spacer` in this column takes the height that is left.
    private func pushesApart(_ handle: WidgetHandle, depth: Int = 0) -> Bool {
        guard depth < 96, let desc = liveWidgets[handle], desc.properties.fixedSizeVertical != true, desc.properties.frame?.height == nil else { return false }
        let children = childMap[handle] ?? []
        return switch desc.kind {
        case .vStack: children.contains { liveWidgets[$0]?.kind == .spacer || pushesApart($0, depth: depth + 1) }
        case .hStack, .zStack, .group: sizingChildren(of: handle).contains { pushesApart($0, depth: depth + 1) }
        default: false
        }
    }

    private func expandsVertically(_ handle: WidgetHandle, depth: Int = 0) -> Bool {
        guard depth < 96, let desc = liveWidgets[handle] else { return false }
        if desc.properties.fixedSizeVertical == true { return false }
        if desc.properties.frame?.maxHeight == .infinity { return true }
        if desc.properties.frame?.height != nil || limit(of: handle, .vertical) > 0 { return false }
        switch desc.kind {
        case .scrollView:
            return desc.properties.scrollAxes?.contains(.vertical) ?? true
        case .group where desc.properties.windowTabs != nil:
            return true
        case .group where hasFixedRatio(handle):
            return false
        case .searchBar: // with what is searched under it
            return (childMap[handle] ?? []).contains { expandsVertically($0, depth: depth + 1) }
        case .lazyHGrid:
            return true
        case .list, .table, .textEditor, .navigationSplitView, .navigationStack, .tabView, .contentUnavailable, .form, .hSplitView, .vSplitView, .canvas:
            return true
        case .color, .shape, .linearGradient, .radialGradient:
            return desc.properties.frame?.maxHeight == nil
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu, .swipeActions, .toolbar:
            if let first = childMap[handle]?.first {
                return expandsVertically(first, depth: depth + 1)
            }
            return false
        case .zStack, .group, .vStack, .hStack:
            if desc.kind == .zStack && desc.properties.gestureKind == "geometry" {
                return false
            }
            if desc.kind == .group && desc.properties.gestureKind == "geometry" && isCustomLayoutSlot(handle) {
                return false
            }
            for child in sizingChildren(of: handle) {
                if expandsVertically(child, depth: depth + 1) {
                    return true
                }
            }
            return false
        default:
            return false
        }
    }

    /// The first widget at or inside `handle` whose properties match. What a sheet shows is not
    /// inside what it is on.
    private func properties(
        inside handle: WidgetHandle,
        depth: Int = 0,
        where matches: (WidgetProperties) -> Bool
    ) -> WidgetProperties? {
        self.handle(inside: handle, depth: depth, where: matches).flatMap { liveWidgets[$0]?.properties }
    }

    private func handle(inside handle: WidgetHandle, depth: Int = 0, where matches: (WidgetProperties) -> Bool) -> WidgetHandle? {
        guard depth < 9, let descriptor = liveWidgets[handle] else { return nil }
        if matches(descriptor.properties) { return handle }
        let isPresenter = descriptor.kind == .sheet || descriptor.kind == .popover
        for child in (childMap[handle] ?? []).prefix(isPresenter ? 1 : .max) {
            if let found = self.handle(inside: child, depth: depth + 1, where: matches) { return found }
        }
        return nil
    }

    /// What `.inspectorColumnWidth` in an inspector asks for, or 0.
    private func inspectorWidth(in handle: WidgetHandle) -> Double {
        (childMap[handle] ?? []).dropFirst().first.flatMap { liveWidgets[$0]?.properties.sidebarWidth } ?? 0
    }

    /// What `.presentationSizing` in a sheet's content asks for, as high as the largest `.height` detent.
    /// 0 is the size of the content.
    private func sheetSize(for content: WidgetHandle) -> (width: Int32, height: Int32) {
        let sizing = properties(inside: content) { $0.presentationSizing != nil }?.presentationSizing
        var size: (width: Int32, height: Int32) = (520, 560)
        if let sizing { size = (Int32(sizing.width ?? 0), Int32(sizing.height ?? 0)) }
        let detents = properties(inside: content) { $0.presentationDetents != nil }?.presentationDetents ?? []
        if let height = detents.compactMap(\.fixedHeight).max() { size.height = Int32(max(1, min(height, 10_000))) }
        return size
    }

    private static let cursorNames = [
        "none": "none", "default": "default", "link": "pointer", "horizontalText": "text", "verticalText": "vertical-text",
        "grabIdle": "grab", "grabActive": "grabbing", "rowResize": "row-resize", "columnResize": "col-resize",
        "frameResize": "nwse-resize", "zoomIn": "zoom-in", "zoomOut": "zoom-out", "rectSelection": "crosshair",
    ]

    /// `.interactiveDismissDisabled`: whether Escape and the close button close a sheet.
    private func syncSheetClosing(for sheet: WidgetHandle) {
        guard let dialog = presentedDialogs[sheet], let content = childMap[sheet]?.dropFirst().first else { return }
        let isLocked = properties(inside: content) { $0.interactiveDismissDisabled == true } != nil
        tepui_adw_dialog_set_can_close(dialog, isLocked ? 0 : 1)
        setSurfaceClass(
            self.handle(inside: content) { $0.sheetBackground != nil || $0.sheetCornerRadius != nil }, "sheet", on: dialog, of: sheet
        )
    }

    /// What a row's view says of the row is in the view's CSS, for the row's class. The line above
    /// is the lower border of the row before.
    private func colorRows(_ rows: [WidgetHandle]) {
        for (index, row) in rows.enumerated() {
            guard let look = liveWidgets[row]?.properties else { continue }
            tepui_row_sync_movable(nativePointers[row], look.movableRow == nil ? 0 : 1, look.rowDrop == nil ? 0 : 1)
            let name = GTK4StyleRenderer.cssClass(for: row, inWindow: windowNumber)
            if look.listRowBackground != nil || look.listRowInsets != nil || look.separatorTintBelow != nil {
                tepui_row_add_css_class(nativePointers[row], name + "-row")
            }
            guard look.separatorTintAbove != nil else { continue }
            let siblings = parentMap[row].flatMap { childMap[$0] } ?? rows
            let place = rows.count == siblings.count ? index : siblings.firstIndex(of: row) ?? 0
            if place > 0, liveWidgets[siblings[place - 1]]?.properties.separatorTintBelow == nil {
                tepui_row_add_css_class(nativePointers[siblings[place - 1]], name + "-next")
            }
        }
    }

    /// `.listRowSpacing`, between the rows of a list or of a section in one.
    private func spaceRows(of parent: WidgetHandle) {
        let spacing = Int32(liveWidgets[parent]?.properties.listRowSpacing ?? 0)
        let rows = (childMap[parent] ?? []).filter { liveWidgets[$0]?.kind != .section }
        for row in rows { tepui_row_set_spacing(nativePointers[row], row == rows.last ? 0 : spacing) }
    }

    /// Gives a bar or a sheet, which belongs to `owner`, the class that `view`'s CSS colors.
    private func setSurfaceClass(_ view: WidgetHandle?, _ part: String, on ptr: UnsafeMutablePointer<GtkWidget>, of owner: WidgetHandle) {
        let name = view.map { GTK4StyleRenderer.cssClass(for: $0, inWindow: windowNumber) + "-" + part }
        if let old = surfaceClasses[owner], old != name { tepui_widget_remove_css_class(ptr, old) }
        if let name { tepui_widget_add_css_class(ptr, name) }
        surfaceClasses[owner] = name
    }

    /// The sheet that shows `handle`.
    private func presentingSheet(of handle: WidgetHandle) -> WidgetHandle? {
        var child = handle
        while let parent = parentMap[child] {
            if liveWidgets[parent]?.kind == .sheet, childMap[parent]?.first != child { return parent }
            child = parent
        }
        return nil
    }

    private func syncRowSeparators(in list: WidgetHandle) {
        let rows = childMap[list] ?? []
        for (index, row) in rows.enumerated() {
            let next = index + 1 < rows.count ? liveWidgets[rows[index + 1]]?.properties : nil
            let isHidden = liveWidgets[row]?.properties.hidesSeparatorBelow == true || next?.hidesSeparatorAbove == true
            tepui_list_row_set_separator_hidden(nativePointers[row], isHidden ? 1 : 0)
        }
    }

    private func isAccessibilityHidden(_ handle: WidgetHandle) -> Bool {
        var cur: WidgetHandle? = handle
        var hops = 0
        while let h = cur, hops < 32 {
            hops += 1
            if let properties = liveWidgets[h]?.properties {
                if properties.accessibilityHidden == true || (h != handle && properties.readsOnlyItsLabel) { return true }
            }
            cur = parentMap[h]
        }
        return false
    }

    private func applyAccessibilityHiddenRecursively(handle: WidgetHandle, hidden: Bool) {
        if let ptr = nativePointers[handle] {
            tepui_accessible_set_hidden(ptr, hidden ? 1 : 0)
        }
        for child in childMap[handle] ?? [] {
            let childOwnHidden = liveWidgets[child]?.properties.accessibilityHidden == true
            let isIgnored = liveWidgets[handle]?.properties.readsOnlyItsLabel == true
            applyAccessibilityHiddenRecursively(handle: child, hidden: hidden || childOwnHidden || isIgnored)
        }
    }

    private func syncKeyboardShortcut(
        for handle: WidgetHandle,
        ptr: UnsafeMutablePointer<GtkWidget>,
        shortcut: KeyboardShortcutDescriptor?
    ) {
        guard let shortcut, let ctx = callbackContexts[handle] else {
            tepui_detach_shortcut_controller(ptr)
            return
        }
        let accel = GTK4StyleRenderer.gtkAccelerator(for: shortcut)
        let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
        accel.withCString { accelPtr in
            tepui_attach_shortcut_controller(ptr, accelPtr, { raw in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    if let backend = box.backend {
                        if backend.liveWidgets[box.handle]?.kind == .toggle {
                            let cur = backend.liveSwitchIsActive(for: box.handle) ?? false
                            backend.emitNativeSwitchToggle(for: box.handle, isOn: !cur)
                        } else {
                            backend.handleNativeClick(box.handle)
                        }
                    }
                }
            }, rawCtx)
        }
    }

    private func syncDropTarget(for handle: WidgetHandle, ptr: UnsafeMutablePointer<GtkWidget>) {
        let accepts = liveWidgets[handle]?.properties.acceptsDrop == true
        guard accepts || dropHandlers[handle] != nil, let ctx = callbackContexts[handle] else {
            tepui_detach_drop_target(ptr)
            return
        }
        let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
        tepui_attach_drop_target(
            ptr,
            { raw, cPayload in
                guard let raw else { return 0 }
                let payload = cPayload.map { String(cString: $0) } ?? ""
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                return MainActor.assumeIsolated {
                    box.backend?.withEventLocation(in: box.handle) {
                        box.backend?.handleNativeDropReceived(box.handle, payload: payload)
                    } == true ? 1 : 0
                }
            },
            { raw, x, y in
                guard let raw else { return 1 }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                return MainActor.assumeIsolated {
                    let event = GestureEvent(kind: .drop, phase: .changed, startX: x, startY: y, x: x, y: y)
                    box.backend?.gestureHandlers[box.handle]?(event)
                    return _DragCenter.isRefused ? 0 : 1
                }
            },
            { raw, hovering in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.withEventLocation(in: box.handle) {
                        box.backend?.handleNativeHoverChange(box.handle, isHovering: hovering != 0)
                    }
                }
            },
            rawCtx
        )
    }

    private func ensureToggleRowStructure(for handle: WidgetHandle, outerBox: UnsafeMutablePointer<GtkWidget>) {
        if toggleSwitches[handle] != nil && toggleLabels[handle] != nil {
            return
        }
        guard let lbl = gtk_label_new(""),
              let sw = gtk_switch_new() else { return }
        tepui_label_set_alignment(lbl, 0)
        gtk_widget_set_hexpand(lbl, 1)
        tepui_widget_set_align(sw, 3, 2)
        let items: [UnsafeMutablePointer<GtkWidget>?] = [lbl, sw]
        items.withUnsafeBufferPointer { buf in
            tepui_box_clear_and_append(outerBox, buf.baseAddress, Int32(buf.count))
        }
        toggleLabels[handle] = lbl
        toggleSwitches[handle] = sw
    }

    private func ensureStepperStructure(
        for handle: WidgetHandle,
        outerBox: UnsafeMutablePointer<GtkWidget>,
        props: WidgetProperties
    ) {
        if stepperSpins[handle] != nil && stepperLabels[handle] != nil {
            return
        }
        let lo = props.rangeLower ?? -1_000_000
        let hi = props.rangeUpper ?? 1_000_000
        let step = props.stepValue ?? 1
        guard let lbl = gtk_label_new(props.title ?? ""),
              let spin = gtk_spin_button_new_with_range(lo, hi, max(0.001, step)) else { return }
        tepui_label_set_alignment(lbl, 0)
        gtk_widget_set_hexpand(lbl, 1)
        let items: [UnsafeMutablePointer<GtkWidget>?] = [lbl, spin]
        items.withUnsafeBufferPointer { buf in
            tepui_box_clear_and_append(outerBox, buf.baseAddress, Int32(buf.count))
        }
        stepperLabels[handle] = lbl
        stepperSpins[handle] = spin
    }

    private func ensureColorPickerStructure(
        for handle: WidgetHandle,
        outerBox: UnsafeMutablePointer<GtkWidget>,
        props: WidgetProperties
    ) {
        if colorPickerButtons[handle] != nil && colorPickerLabels[handle] != nil {
            return
        }
        let withAlpha: gboolean = (props.isOn ?? true) ? 1 : 0
        let rawCtx = callbackContexts[handle].map { Unmanaged.passUnretained($0).toOpaque() }
        guard let lbl = gtk_label_new(props.title ?? ""),
              let btn = tepui_color_dialog_button_new(withAlpha, { raw, hexPtr in
                  guard let raw, let hexPtr else { return }
                  let hex = String(cString: hexPtr)
                  let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                  MainActor.assumeIsolated {
                      box.backend?.handleNativeColorChange(box.handle, hex: hex)
                  }
              }, rawCtx) else { return }
        tepui_label_set_alignment(lbl, 0)
        gtk_widget_set_hexpand(lbl, 1)
        tepui_widget_set_align(btn, 3, 2)
        let items: [UnsafeMutablePointer<GtkWidget>?] = [lbl, btn]
        items.withUnsafeBufferPointer { buf in
            tepui_box_clear_and_append(outerBox, buf.baseAddress, Int32(buf.count))
        }
        colorPickerLabels[handle] = lbl
        colorPickerButtons[handle] = btn
    }

    private func handleNativeColorChange(_ handle: WidgetHandle, hex: String) {
        guard !syncingColorPickerHandles.contains(handle) else { return }
        if let prev = liveWidgets[handle]?.properties.color,
           let parsed = ColorValue.fromHex(hex),
           abs(prev.red - parsed.red) < 0.005,
           abs(prev.green - parsed.green) < 0.005,
           abs(prev.blue - parsed.blue) < 0.005,
           abs(prev.opacity - parsed.opacity) < 0.005 {
            return
        }
        textHandlers[handle]?(hex)
    }

    public func liveColorPickerHex(for handle: WidgetHandle) -> String? {
        guard let btn = colorPickerButtons[handle],
              let dup = tepui_color_dialog_button_dup_hex(btn) else { return nil }
        let hex = String(cString: dup)
        g_free(dup)
        return hex
    }

    public func emitNativeColorChange(for handle: WidgetHandle, red: Double, green: Double, blue: Double, opacity: Double = 1.0) {
        guard let btn = colorPickerButtons[handle] else { return }
        tepui_color_dialog_button_set_rgba(btn, red, green, blue, opacity)
    }

    private func keepOnlyChildren(_ children: [WidgetHandle], inGrid grid: UnsafeMutablePointer<GtkWidget>) {
        children.map { nativePointers[$0] }.withUnsafeBufferPointer { tepui_grid_keep(grid, $0.baseAddress, Int32($0.count)) }
    }

    private func layoutGrid(
        parent: WidgetHandle,
        parentPtr: UnsafeMutablePointer<GtkWidget>,
        descriptor: WidgetDescriptor,
        children: [WidgetHandle]
    ) {
        let rowSpacing = Int32((descriptor.properties.spacing ?? 8).rounded())
        let colSpacing = Int32((descriptor.properties.gridHorizontalSpacing ?? descriptor.properties.spacing ?? 8).rounded())
        tepui_grid_set_spacing(parentPtr, rowSpacing, colSpacing, 0)
        keepOnlyChildren(children.flatMap { liveWidgets[$0]?.kind == .gridRow ? childMap[$0] ?? [] : [$0] }, inGrid: parentPtr)

        let gridAlign = descriptor.properties.alignment ?? .center
        let cellHCode: Int32 = switch gridAlign.horizontal.kind {
        case .leading, .listRowSeparatorLeading: 1
        case .center: 2
        case .trailing, .listRowSeparatorTrailing: 3
        }
        let cellVCode: Int32 = switch gridAlign.vertical.kind {
        case .top, .firstTextBaseline: 1
        case .center: 2
        case .bottom, .lastTextBaseline: 3
        }

        var maxCols = 1
        var columnAlignments: [Int: HorizontalAlignment] = [:]
        for childHandle in children where liveWidgets[childHandle]?.kind == .gridRow {
            var column = 0
            for cell in childMap[childHandle] ?? [] {
                let cellProps = liveWidgets[cell]?.properties
                if let alignment = cellProps?.gridColumnAlignment { columnAlignments[column] = alignment }
                column += cellProps?.gridCellColumns ?? 1
            }
            maxCols = max(maxCols, column)
        }

        for (rowIdx, childHandle) in children.enumerated() {
            if liveWidgets[childHandle]?.kind == .gridRow {
                let rowCells = childMap[childHandle] ?? []
                let rowVCode: Int32 = switch liveWidgets[childHandle]?.properties.verticalAlignment?.kind {
                case nil: cellVCode
                case .top, .firstTextBaseline: 1
                case .center: 2
                case .bottom, .lastTextBaseline: 3
                }
                var column = 0
                for cellHandle in rowCells {
                    let cellProps = liveWidgets[cellHandle]?.properties
                    let span = cellProps?.gridCellColumns ?? 1
                    if let cellPtr = nativePointers[cellHandle] {
                        func code(_ part: Double) -> Int32 { part < 0.25 ? 1 : part > 0.75 ? 3 : 2 }
                        if let anchor = cellProps?.gridCellAnchor {
                            stackPlaces[cellHandle] = (code(anchor.x), code(anchor.y))
                            tepui_widget_set_align(cellPtr, code(anchor.x), code(anchor.y))
                        } else {
                            let columnCode: Int32 = switch columnAlignments[column]?.kind {
                            case nil: cellHCode
                            case .leading, .listRowSeparatorLeading: 1
                            case .center: 2
                            case .trailing, .listRowSeparatorTrailing: 3
                            }
                            stackPlaces[cellHandle] = (columnCode, rowVCode)
                            let fillsH = cellProps?.frame?.width == nil && expandsHorizontally(cellHandle)
                            let fillsV = cellProps?.frame?.height == nil && expandsVertically(cellHandle)
                            if fillsH { gtk_widget_set_hexpand(cellPtr, 1) }
                            tepui_widget_set_align(cellPtr, fillsH ? 0 : columnCode, fillsV ? 0 : rowVCode)
                        }
                        tepui_grid_attach(parentPtr, cellPtr, Int32(column), Int32(rowIdx), Int32(span), 1)
                    }
                    column += span
                }
            } else if let fullPtr = nativePointers[childHandle] {
                let isUnsized = liveWidgets[childHandle]?.properties.gridCellUnsizedAxes?.contains(.horizontal) == true
                let fills = liveWidgets[childHandle]?.kind == .divider || expandsHorizontally(childHandle)
                gtk_widget_set_hexpand(fullPtr, fills && !isUnsized ? 1 : 0)
                if !fills {
                    stackPlaces[childHandle] = (cellHCode, cellVCode)
                    tepui_widget_set_align(fullPtr, cellHCode, cellVCode)
                }
                tepui_grid_attach(parentPtr, fullPtr, 0, Int32(rowIdx), Int32(maxCols), 1)
            }
        }
    }

    private func layoutLazyGrid(
        parent: WidgetHandle,
        parentPtr: UnsafeMutablePointer<GtkWidget>,
        descriptor: WidgetDescriptor,
        children: [WidgetHandle]
    ) {
        let spacing = descriptor.properties.spacing ?? 8
        let isVertical = descriptor.kind == .lazyVGrid
        let availSize = isVertical ? descriptor.properties.frame?.width : descriptor.properties.frame?.height
        let plan = GTK4StyleRenderer.lazyGridTrackPlan(
            specs: descriptor.properties.gridColumnSpecs,
            fallbackCount: descriptor.properties.gridColumnCount,
            availableSize: availSize,
            spacing: spacing
        )
        let sp = Int32(spacing.rounded())
        tepui_grid_set_spacing(parentPtr, sp, sp, (isVertical && plan.isHomogeneous) ? 1 : 0)
        keepOnlyChildren(children, inGrid: parentPtr)

        let tracks = max(1, plan.trackCount)
        var line = 0, track = 0
        for childHandle in children {
            guard let childPtr = nativePointers[childHandle] else { continue }
            if track == tracks || (track > 0 && liveWidgets[childHandle]?.properties.sectionPart == .section) {
                (line, track) = (line + 1, 0)
            }
            if liveWidgets[childHandle]?.properties.sectionPart == .section {
                // A row or column of its own, across all tracks.
                if isVertical { gtk_widget_set_hexpand(childPtr, 1) } else { gtk_widget_set_vexpand(childPtr, 1) }
                tepui_widget_set_align(childPtr, isVertical ? 0 : -1, isVertical ? -1 : 0)
                tepui_grid_attach(
                    parentPtr, childPtr, isVertical ? 0 : Int32(line), isVertical ? Int32(line) : 0,
                    isVertical ? Int32(tracks) : 1, isVertical ? 1 : Int32(tracks)
                )
                line += 1
                continue
            }
            if track < plan.fixedTrackSizes.count, let fixedSize = plan.fixedTrackSizes[track] {
                if isVertical {
                    tepui_widget_set_size_request(childPtr, Int32(fixedSize), -1)
                    gtk_widget_set_hexpand(childPtr, 0)
                } else {
                    tepui_widget_set_size_request(childPtr, -1, Int32(fixedSize))
                    gtk_widget_set_vexpand(childPtr, 0)
                }
            } else if isVertical {
                gtk_widget_set_hexpand(childPtr, 1)
            } else {
                gtk_widget_set_vexpand(childPtr, 1)
            }
            // Where a cell smaller than its room is: in the middle, unless its `GridItem` says otherwise.
            let specs = descriptor.properties.gridColumnSpecs ?? []
            let spec = specs.count == tracks ? specs[track] : specs.count == 1 ? specs[0] : ""
            let names = spec.split(separator: "@").dropFirst().first?.split(separator: ",") ?? []
            func code(_ name: Substring?) -> Int32 { name == "leading" || name == "top" ? 1 : name == "trailing" || name == "bottom" ? 3 : 2 }
            let frame = liveWidgets[childHandle]?.properties.frame
            tepui_widget_set_align(
                childPtr,
                frame?.width == nil && expandsHorizontally(childHandle) ? 0 : code(names.first),
                frame?.height == nil && expandsVertically(childHandle) ? 0 : code(names.last)
            )
            tepui_grid_attach(parentPtr, childPtr, Int32(isVertical ? track : line), Int32(isVertical ? line : track), 1, 1)
            track += 1
        }
        // GTK has no tracks without a child in them, so the others would be wider.
        if line == 0, track > 0, track < tracks, let filler = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) {
            if isVertical { gtk_widget_set_hexpand(filler, 1) } else { gtk_widget_set_vexpand(filler, 1) }
            tepui_grid_attach(
                parentPtr, filler, isVertical ? Int32(track) : 0, isVertical ? 0 : Int32(track),
                isVertical ? Int32(tracks - track) : 1, isVertical ? 1 : Int32(tracks - track)
            )
        }
    }

    /// Prepares the box of a section. Its header and footer come after the rows, so that they are above them.
    private func partsOfSection(_ children: [WidgetHandle], in box: UnsafeMutablePointer<GtkWidget>) -> [UnsafeMutablePointer<GtkWidget>?] {
        tepui_section_configure(box)
        func place(_ child: WidgetHandle) -> Int32 {
            switch liveWidgets[child]?.properties.sectionPart {
            case .header: 1
            case .footer: 2
            case .pinnedHeader: 5
            case .pinnedFooter: 6
            case .section, nil: 0
            }
        }
        if children.contains(where: { place($0) > 4 }) { tepui_section_follow_place(box) }
        for child in children { tepui_section_set_part(nativePointers[child], place(child)) }
        return (children.filter { place($0) == 0 } + children.filter { place($0) != 0 }).map { nativePointers[$0] }
    }

    private func layoutTable(
        parent: WidgetHandle,
        parentPtr: UnsafeMutablePointer<GtkWidget>,
        descriptor: WidgetDescriptor,
        rowHandles: [WidgetHandle],
        hasNewRows: Bool = true
    ) {
        let props = descriptor.properties
        setCSSClass("tepui-bordered", props.isBordered == true, on: parentPtr)
        let specs = GTK4StyleRenderer.tableColumnLayout(for: props)
        let minWidths = props.tableColumnMinWidths ?? []
        let rawCtx = callbackContexts[parent].map { Unmanaged.passUnretained($0).toOpaque() }

        // Wire keyboard navigation (Up/Down/Home/End/Space/Return) on the table container.
        if let rawCtx {
            tepui_attach_key_controller(parentPtr, { raw, keyval, state in
                guard let raw else { return 0 }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                return MainActor.assumeIsolated {
                    box.backend?.handleNativeKeyPress(box.handle, keyval: keyval, state: state) == true ? 1 : 0
                }
            }, rawCtx)
        }

        // Release previous column size groups before rebuilding.
        if let oldGroups = tableColumnSizeGroups.removeValue(forKey: parent) {
            for sg in oldGroups { tepui_size_group_unref(sg) }
        }
        var colSizeGroups: [UnsafeMutableRawPointer] = []
        for _ in 0..<specs.count {
            if let sg = tepui_size_group_new_horizontal() {
                colSizeGroups.append(sg)
            }
        }
        let hasColumnMenu = !(props.tableColumnStates?.isEmpty ?? true)
        let trailingMenuSizeGroup = hasColumnMenu ? tepui_size_group_new_horizontal() : nil
        if let trailingMenuSizeGroup {
            colSizeGroups.append(trailingMenuSizeGroup)
        }
        tableColumnSizeGroups[parent] = colSizeGroups

        var tableItems: [UnsafeMutablePointer<GtkWidget>?] = []
        if props.hidesColumnHeaders == true {
            tableHeaderBoxes.removeValue(forKey: parent)
            tableColumnMenuButtons.removeValue(forKey: parent)
        } else if !specs.isEmpty, let headerBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12) {
            tepui_widget_add_css_class(headerBox, "heading")
            tepui_apply_margins(headerBox, 4, 4, 12, 12)
            var headerWidgets: [UnsafeMutablePointer<GtkWidget>?] = []
            for (colIdx, spec) in specs.enumerated() {
                var titleText = spec.title
                if props.sortColumnIndex == colIdx {
                    titleText += (props.sortAscending == false) ? " ▼" : " ▲"
                }
                let btn = titleText.withCString { tPtr in
                    tepui_header_sort_button_new(
                        tPtr,
                        { raw, idx in
                            guard let raw else { return }
                            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                            MainActor.assumeIsolated {
                                box.backend?.handleNativeDoubleChange(box.handle, value: Double(idx))
                            }
                        },
                        rawCtx,
                        Int32(colIdx)
                    )
                }
                if let btn {
                    let minW = colIdx < minWidths.count ? Int(minWidths[colIdx].rounded()) : 0
                    if let w = spec.fixedWidth {
                        tepui_widget_set_size_request(btn, Int32(max(w, minW)), -1)
                        gtk_widget_set_hexpand(btn, 0)
                    } else {
                        if minW > 0 {
                            tepui_widget_set_size_request(btn, Int32(minW), -1)
                        }
                        gtk_widget_set_hexpand(btn, 1)
                    }
                    if colIdx < specs.count && colIdx < colSizeGroups.count {
                        tepui_size_group_add(colSizeGroups[colIdx], btn)
                    }
                    headerWidgets.append(btn)
                }
            }
            if let colStates = props.tableColumnStates, !colStates.isEmpty,
               let menuBtn = tepui_menu_button_new("Columns"),
               let menuBox = tepui_menu_button_get_box(menuBtn) {
                tepui_widget_add_css_class(menuBtn, "flat")
                var toggles: [UnsafeMutablePointer<GtkWidget>?] = []
                for colState in colStates {
                    let chk = colState.title.withCString { titlePtr in
                        colState.id.withCString { idPtr in
                            tepui_column_toggle_check_new(
                                titlePtr,
                                colState.isVisible ? 1 : 0,
                                idPtr,
                                { raw, cID in
                                    guard let raw, let cID else { return }
                                    let colID = String(cString: cID)
                                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                                    MainActor.assumeIsolated {
                                        box.backend?.handleNativeTextChange(box.handle, text: "column:\(colID)")
                                    }
                                },
                                rawCtx
                            )
                        }
                    }
                    toggles.append(chk)
                }
                toggles.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(menuBox, buf.baseAddress, Int32(buf.count))
                }
                if let trailingMenuSizeGroup {
                    tepui_size_group_add(trailingMenuSizeGroup, menuBtn)
                }
                tableColumnMenuButtons[parent] = menuBtn
                headerWidgets.append(menuBtn)
            } else {
                tableColumnMenuButtons.removeValue(forKey: parent)
            }
            headerWidgets.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(headerBox, buf.baseAddress, Int32(buf.count))
            }
            tableHeaderBoxes[parent] = headerBox
            tableItems.append(headerBox)
            if let sep = gtk_separator_new(GTK_ORIENTATION_HORIZONTAL) {
                tableItems.append(sep)
            }
        }
        var rowItems: [UnsafeMutablePointer<GtkWidget>] = []
        for rowHandle in rowHandles {
            let rowCells = childMap[rowHandle] ?? []
            var rowWidgets: [UnsafeMutablePointer<GtkWidget>?] = []
            for (cellIdx, cellHandle) in rowCells.enumerated() where cellIdx < specs.count {
                if let cellPtr = nativePointers[cellHandle] {
                    let minW = cellIdx < minWidths.count ? Int(minWidths[cellIdx].rounded()) : 0
                    if let w = specs[cellIdx].fixedWidth {
                        tepui_widget_set_size_request(cellPtr, Int32(max(w, minW)), -1)
                        gtk_widget_set_hexpand(cellPtr, 0)
                    } else {
                        if minW > 0 {
                            tepui_widget_set_size_request(cellPtr, Int32(minW), -1)
                        }
                        gtk_widget_set_hexpand(cellPtr, 1)
                    }
                    if cellIdx < colSizeGroups.count {
                        tepui_size_group_add(colSizeGroups[cellIdx], cellPtr)
                    }
                    rowWidgets.append(cellPtr)
                }
            }
            if let rowPtr = nativePointers[rowHandle] {
                tepui_widget_add_css_class(rowPtr, "tepui-table-row")
                tepui_box_set_spacing(rowPtr, 12)
                if let trailingMenuSizeGroup {
                    let spacer: UnsafeMutablePointer<GtkWidget>?
                    if let existing = tableRowTrailingSpacers[rowHandle] {
                        spacer = existing
                    } else if let created = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0) {
                        spacer = tepui_ref_sink_widget(created)
                        tableRowTrailingSpacers[rowHandle] = spacer
                    } else {
                        spacer = nil
                    }
                    if let spacer {
                        gtk_widget_set_hexpand(spacer, 0)
                        tepui_size_group_add(trailingMenuSizeGroup, spacer)
                        rowWidgets.append(spacer)
                    }
                }
                rowWidgets.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(rowPtr, buf.baseAddress, Int32(buf.count))
                }
                rowItems.append(rowPtr)
            }
        }
        if let scroller = layoutTableRows(rowItems, of: parent, properties: props, hasNewRows: hasNewRows) {
            tableItems.append(scroller)
        }
        tableItems.withUnsafeBufferPointer { buf in
            tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
        }
    }

    private func setCSSClass(_ name: String, _ isSet: Bool, on widget: UnsafeMutablePointer<GtkWidget>) {
        if isSet { tepui_widget_add_css_class(widget, name) } else { tepui_widget_remove_css_class(widget, name) }
    }

    /// The part of a table that scrolls: the rows that are built, between two spacers for the others.
    private struct TableBody {
        var scroller: UnsafeMutablePointer<GtkWidget>
        var rows: UnsafeMutablePointer<GtkWidget>
        var above: UnsafeMutablePointer<GtkWidget>
        var below: UnsafeMutablePointer<GtkWidget>
        var built: [UnsafeMutablePointer<GtkWidget>] = []
        /// Which rows those are.
        var range = 0..<0
        var heights: LazyRowHeights?
        /// The first row and the number of rows asked for last.
        var requested: Range<Int>?
        /// A row to scroll to when it is built.
        var target: Int?
    }

    private func newTableBody(for table: WidgetHandle) -> TableBody? {
        var rows: UnsafeMutablePointer<GtkWidget>?
        guard let scroller = tepui_ref_sink_widget(tepui_table_body_new(Int32(liveWidgets[table]?.properties.spacing ?? 8), &rows)), let rows,
              let above = tepui_ref_sink_widget(gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)),
              let below = tepui_ref_sink_widget(gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)),
              let context = callbackContexts[table] else { return nil }
        tepui_lazy_watch_start(rows, { raw in
            guard let raw else { return }
            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { box.backend?.requestTableRows(for: box.handle) }
        }, Unmanaged.passUnretained(context).toOpaque())
        return TableBody(scroller: scroller, rows: rows, above: above, below: below)
    }

    private func layoutTableRows(
        _ built: [UnsafeMutablePointer<GtkWidget>],
        of table: WidgetHandle,
        properties: WidgetProperties,
        hasNewRows: Bool
    ) -> UnsafeMutablePointer<GtkWidget>? {
        guard var body = tableBodies[table] ?? newTableBody(for: table) else { return nil }
        let start = properties.visibleRowStart ?? 0
        let total = max(properties.totalRowCount ?? 0, start + built.count)
        let spacing = tepui_slot_get_spacing(built.first ?? body.above)
        let hasMoved = hasNewRows && body.range.lowerBound != start && body.requested?.lowerBound == start
        if hasNewRows {
            body.range = start..<(start + built.count)
            // The keyboard moved it: the last request no longer stands.
            if body.requested?.lowerBound != start { body.requested = nil }
        }
        for (index, row) in built.enumerated() {
            setCSSClass("tepui-alternate", properties.alternatesRows == true && !(start + index).isMultiple(of: 2), on: row)
        }
        body.built = built
        body.heights?.total = total

        let items: [UnsafeMutablePointer<GtkWidget>?] = [body.above] + built + [body.below]
        items.withUnsafeBufferPointer { tepui_box_clear_and_append(body.rows, $0.baseAddress, Int32($0.count)) }
        var excess = 0.0
        if hasMoved, var heights = body.heights, let viewport = lazyViewport(body.rows, isPanel: true),
           let top = startOfBuilt(built, spacing: spacing, viewport: viewport) {
            excess = heights.fitLeading(start, to: top)
            body.heights = heights
        }
        tableBodies[table] = body
        sizeTableSpacers(of: table, total: total, spacing: spacing)
        tepui_table_body_fit(body.scroller, built.count >= total ? 1 : 0)
        if abs(excess) >= 0.5 { tepui_scroll_content_by(body.rows, -excess) }
        showTableTarget(of: table)
        tepui_lazy_queue(body.rows)
        return body.scroller
    }

    private func sizeTableSpacers(of table: WidgetHandle, total: Int, spacing: Double) {
        guard let body = tableBodies[table] else { return }
        let unmeasuredRowHeight = 32.0
        for (spacer, rows) in [(body.above, 0..<body.range.lowerBound), (body.below, body.range.upperBound..<max(total, body.range.upperBound))] {
            let height = body.heights?.sum(rows) ?? Double(rows.count) * unmeasuredRowHeight
            tepui_widget_set_visible(spacer, rows.isEmpty ? 0 : 1)
            tepui_lazy_placeholder_set_height(spacer, max(0, height - spacing))
        }
    }

    /// Scrolls to the row the arrow keys moved to, once it is there.
    private func showTableTarget(of table: WidgetHandle) {
        guard let body = tableBodies[table], let target = body.target, body.range.contains(target),
              body.built.indices.contains(target - body.range.lowerBound) else { return }
        tableBodies[table]?.target = nil
        tepui_scroll_into_view(body.built[target - body.range.lowerBound], 0, 0, 0)
    }

    /// After a layout: remembers the rows' heights, and asks for others if the viewport needs them.
    private func requestTableRows(for table: WidgetHandle) {
        guard var body = tableBodies[table], let total = liveWidgets[table]?.properties.totalRowCount else { return }
        tepui_table_body_fit(body.scroller, body.built.count >= total ? 1 : 0)
        guard body.built.count < total, let viewport = lazyViewport(body.rows, isPanel: true),
              let first = body.built.first.flatMap(slotPlace), let last = body.built.last.flatMap(slotPlace) else { return }
        let spacing = tepui_slot_get_spacing(body.built[0])
        let bottom = last.top + last.height + spacing
        guard bottom > first.top else { return }
        let isNew = body.heights.map { abs($0.width - viewport.width) > 1 } ?? true
        var heights = body.heights.flatMap { isNew ? nil : $0 }
            ?? LazyRowHeights(total: total, width: viewport.width, estimate: (bottom - first.top) / Double(body.built.count))
        heights.total = total
        let tops = body.built.map { slotPlace($0)?.top ?? 0 } + [bottom]
        for row in body.built.indices { heights[body.range.lowerBound + row] = tops[row + 1] - tops[row] }
        body.heights = heights
        tableBodies[table] = body
        if isNew { sizeTableSpacers(of: table, total: total, spacing: spacing) }

        let span = LazyRowsSpan(
            group: 0, first: 0, count: body.range.lowerBound, builtFirst: body.range.lowerBound,
            builtCount: body.built.count, builtWidgets: body.built.count, total: total
        )
        let geometry = LazyRowsGeometry(hiddenTop: 0, builtTop: first.top, builtBottom: bottom, heights: heights)
        guard geometry.neededRows(in: viewport.rows, span) != nil,
              let visible = geometry.visibleRows(in: viewport.rows, span) else { return }
        // With the rows in view in the middle. A tall table needs more rows than it starts with.
        let size = min(total, max(body.built.count, visible.count * 5 / 2))
        let start = min(max(0, visible.lowerBound - (size - visible.count) / 2), total - size)
        let wanted = start..<(start + size)
        guard wanted != body.range, wanted != body.requested else { return }
        tableBodies[table]?.requested = wanted
        textHandlers[table]?("window:\(start)+\(size)")
    }
    private func handleNativePresentationClosed(_ handle: WidgetHandle) {
        guard !programmaticallyClosingPresentations.contains(handle) else { return }
        if liveWidgets[handle]?.kind == .sheet,
           let hostPtr = nativePointers[handle],
           tepui_widget_has_realized_root(hostPtr) != 0,
           let ctx = callbackContexts[handle] {
            // Defer sheet child teardown and Swift action dispatch onto GLib's idle queue so
            // AdwDialogHost finishes its internal close sequence before any child widget is freed.
            let rawCtx = Unmanaged.passRetained(ctx).toOpaque()
            _ = tepui_schedule_idle({ raw in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeRetainedValue()
                MainActor.assumeIsolated {
                    box.backend?.finishNativePresentationClosed(box.handle)
                }
            }, rawCtx)
            return
        }
        finishNativePresentationClosed(handle)
    }

    private func finishNativePresentationClosed(_ handle: WidgetHandle) {
        if let dialog = presentedDialogs.removeValue(forKey: handle) {
            if let sig = presentedDialogClosedSignals.removeValue(forKey: handle) {
                tepui_disconnect_handler(dialog, sig)
            }
            if let sig = presentedAlertResponseSignals.removeValue(forKey: handle) {
                tepui_disconnect_handler(dialog, sig)
            }
            if liveWidgets[handle]?.kind == .sheet {
                tepui_adw_dialog_set_child(dialog, nil)
            }
            tepui_adw_dialog_unref(dialog)
        }
        presentedAlertButtonMap.removeValue(forKey: handle)
        presentedAlertOrderedLabels.removeValue(forKey: handle)
        actions[handle]?()
    }

    private func handleNativeAlertResponse(_ handle: WidgetHandle, responseID: String) {
        guard !programmaticallyClosingPresentations.contains(handle) else { return }
        programmaticallyClosingPresentations.insert(handle)
        let btnHandle = presentedAlertButtonMap[handle]?[responseID]
        // Clear dialog tracking before invoking Swift actions so re-entrant reconcile is clean.
        if let dialog = presentedDialogs.removeValue(forKey: handle) {
            if let sig = presentedDialogClosedSignals.removeValue(forKey: handle) {
                tepui_disconnect_handler(dialog, sig)
            }
            if let sig = presentedAlertResponseSignals.removeValue(forKey: handle) {
                tepui_disconnect_handler(dialog, sig)
            }
            tepui_adw_dialog_unref(dialog)
        }
        presentedAlertButtonMap.removeValue(forKey: handle)
        presentedAlertOrderedLabels.removeValue(forKey: handle)
        programmaticallyClosingPresentations.remove(handle)

        if let btnHandle {
            actions[btnHandle]?()
        } else {
            actions[handle]?()
        }
    }

    private func ensureSearchBarStructure(for handle: WidgetHandle, outerBox: UnsafeMutablePointer<GtkWidget>) {
        if searchBarEntries[handle] != nil && searchBarContentBoxes[handle] != nil {
            return
        }
        guard let entry = gtk_search_entry_new(),
              let contentBox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) else {
            return
        }
        gtk_widget_set_hexpand(entry, 1)
        gtk_widget_set_hexpand(contentBox, 1)
        gtk_widget_set_vexpand(contentBox, 1)
        let parts: [UnsafeMutablePointer<GtkWidget>?] = [tepui_search_button_new(entry), entry, contentBox]
        parts.withUnsafeBufferPointer { buf in
            tepui_box_clear_and_append(outerBox, buf.baseAddress, Int32(buf.count))
        }
        searchBarEntries[handle] = entry
        searchBarContentBoxes[handle] = contentBox
        if let ctx = callbackContexts[handle] {
            _ = tepui_connect_entry_activate(entry, { raw in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { box.backend?.handleNativeClick(box.handle) }
            }, Unmanaged.passUnretained(ctx).toOpaque())
        }
    }

    private func ensureToolbarStructure(for handle: WidgetHandle, toolbarView: UnsafeMutablePointer<GtkWidget>) {
        if toolbarTopBars[handle] != nil && toolbarContentBoxes[handle] != nil && toolbarBottomBars[handle] != nil {
            return
        }
        guard let topBar = tepui_inline_header_bar_new(),
              let windowTitle = tepui_window_title_new(""),
              let leadingBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6),
              let principalBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6),
              let titleMenuBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0),
              let trailingBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6),
              let contentBox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0),
              let bottomBar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6) else {
            return
        }
        // Keep strong references on slot boxes so reparenting into hoisted ancestor AdwHeaderBars never drops refcount to 0.
        let retainedTitle = tepui_ref_sink_widget(windowTitle)!
        let retainedLeading = tepui_ref_sink_widget(leadingBox)!
        let retainedPrincipal = tepui_ref_sink_widget(principalBox)!
        let retainedTrailing = tepui_ref_sink_widget(trailingBox)!

        tepui_header_bar_pack_start(topBar, retainedLeading)
        tepui_header_bar_set_title_widget(topBar, retainedPrincipal)
        tepui_header_bar_pack_end(topBar, retainedTrailing)

        gtk_widget_set_hexpand(contentBox, 1)
        gtk_widget_set_vexpand(contentBox, 1)

        tepui_widget_add_css_class(bottomBar, "toolbar")
        gtk_widget_set_hexpand(bottomBar, 1)

        tepui_widget_set_visible(topBar, 0)
        tepui_widget_set_visible(bottomBar, 0)

        tepui_toolbar_view_add_top_bar(toolbarView, topBar)
        tepui_toolbar_view_set_content(toolbarView, contentBox)
        tepui_toolbar_view_add_bottom_bar(toolbarView, bottomBar)

        toolbarTopBars[handle] = topBar
        toolbarWindowTitles[handle] = retainedTitle
        toolbarLeadingBoxes[handle] = retainedLeading
        toolbarPrincipalBoxes[handle] = retainedPrincipal
        toolbarTitleMenuBoxes[handle] = tepui_ref_sink_widget(titleMenuBox)!
        toolbarTrailingBoxes[handle] = retainedTrailing
        toolbarContentBoxes[handle] = contentBox
        toolbarBottomBars[handle] = bottomBar
    }

    private func findToolbarChromeAncestor(for toolbarHandle: WidgetHandle) -> (host: WidgetHandle, isSplitSidebar: Bool)? {
        var child = toolbarHandle
        var current = parentMap[toolbarHandle]
        var hops = 0
        while let ancestor = current, hops < 16 {
            hops += 1
            guard let kind = liveWidgets[ancestor]?.kind else { break }
            switch kind {
            case .navigationStack:
                return (ancestor, false)
            case .navigationSplitView:
                let kids = childMap[ancestor] ?? []
                let isSidebar = kids.first == child
                return (ancestor, isSidebar)
            case .tabView:
                return nil
            case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
                // Only walk through the base view (child[0]); modal contents keep their own chrome.
                guard childMap[ancestor]?.first == child else { return nil }
                child = ancestor
                current = parentMap[ancestor]
            default:
                child = ancestor
                current = parentMap[ancestor]
            }
        }
        return nil
    }

    private func hoistDescendantToolbars(under ancestor: WidgetHandle, depth: Int = 0) {
        guard depth < 16 else { return }
        for child in childMap[ancestor] ?? [] {
            guard let kind = liveWidgets[child]?.kind else { continue }
            if kind == .toolbar {
                syncToolbarPlacement(for: child)
                // Also hoist chained inner `.toolbar` modifiers attached to this toolbar's content.
                for inner in childMap[child] ?? [] where liveWidgets[inner]?.properties.toolbarPlacement == nil {
                    if liveWidgets[inner]?.kind == .toolbar {
                        syncToolbarPlacement(for: inner)
                        hoistDescendantToolbars(under: inner, depth: depth + 1)
                    } else {
                        hoistDescendantToolbars(under: inner, depth: depth + 1)
                    }
                }
            } else if kind == .sheet || kind == .popover || kind == .alert || kind == .confirmationDialog || kind == .contextMenu {
                if let base = childMap[child]?.first {
                    if liveWidgets[base]?.kind == .toolbar {
                        syncToolbarPlacement(for: base)
                    }
                    hoistDescendantToolbars(under: base, depth: depth + 1)
                }
            } else if kind != .navigationStack && kind != .navigationSplitView && kind != .tabView {
                hoistDescendantToolbars(under: child, depth: depth + 1)
            }
        }
    }

    @discardableResult
    private func configureSplitPaneNestedNavStackChrome(
        under paneRoot: WidgetHandle,
        showStart: Bool,
        showEnd: Bool,
        depth: Int = 0
    ) -> Bool {
        guard depth < 10, let kind = liveWidgets[paneRoot]?.kind else { return false }
        if kind == .navigationStack {
            if let navHB = navStackHeaderBars[paneRoot] {
                tepui_header_bar_set_show_title_buttons(navHB, showStart ? 1 : 0, showEnd ? 1 : 0)
                return true
            }
            return false
        }
        if kind == .navigationSplitView || kind == .list || kind == .scrollView { return false }
        for child in childMap[paneRoot] ?? [] {
            if configureSplitPaneNestedNavStackChrome(under: child, showStart: showStart, showEnd: showEnd, depth: depth + 1) {
                return true
            }
        }
        return false
    }

    private func syncToolbarPlacement(for handle: WidgetHandle) {
        guard let topBar = toolbarTopBars[handle],
              let leadingBox = toolbarLeadingBoxes[handle],
              let principalBox = toolbarPrincipalBoxes[handle],
              let trailingBox = toolbarTrailingBoxes[handle],
              let bottomBar = toolbarBottomBars[handle] else {
            return
        }
        let hasPrincipal = tepui_box_child_count(principalBox) > 0
        let chrome = findToolbarChromeAncestor(for: handle)
        if let menuBox = toolbarTitleMenuBoxes[handle] {
            if tepui_box_child_count(menuBox) == 0 {
                tepui_detach_from_parent(menuBox)
            } else if !hasPrincipal, let host = chrome?.host, let titleBox = navStackTitleBoxes[host] {
                tepui_box_append_moving(titleBox, menuBox)
            } else {
                tepui_box_append_moving(leadingBox, menuBox) // the title isn't one that can have it
            }
        }
        let hasLeading = tepui_box_child_count(leadingBox) > 0
        let hasTrailing = tepui_box_child_count(trailingBox) > 0
        let hasTop = hasLeading || hasPrincipal || hasTrailing
        let hasBottom = tepui_box_child_count(bottomBar) > 0

        tepui_widget_set_visible(leadingBox, hasLeading ? 1 : 0)
        tepui_widget_set_visible(principalBox, hasPrincipal ? 1 : 0)
        tepui_widget_set_visible(trailingBox, hasTrailing ? 1 : 0)
        tepui_widget_set_visible(bottomBar, hasBottom ? 1 : 0)

        if let (host, isSplitSidebar) = chrome {
            if liveWidgets[host]?.kind == .navigationStack,
               let navHB = navStackHeaderBars[host],
               let navTitle = navStackTitleBoxes[host] {
                hoistedToolbarHost[handle] = host
                navStackHoistedToolbars[host, default: []].insert(handle)
                tepui_widget_set_visible(topBar, 0)
                if hasLeading {
                    tepui_header_bar_pack_start(navHB, leadingBox)
                } else {
                    tepui_detach_from_parent(leadingBox)
                }
                if hasTrailing {
                    tepui_header_bar_pack_end(navHB, trailingBox)
                } else {
                    tepui_detach_from_parent(trailingBox)
                }
                if hasPrincipal {
                    tepui_header_bar_set_title_widget(navHB, principalBox)
                } else {
                    let anyOtherPrincipal = (navStackHoistedToolbars[host] ?? []).contains { other in
                        other != handle && (toolbarPrincipalBoxes[other].map { tepui_box_child_count($0) > 0 } ?? false)
                    }
                    if !anyOtherPrincipal {
                        tepui_header_bar_set_title_widget(navHB, navTitle)
                    }
                }
                updateNavigationStackHeader(for: host)
                return
            } else if liveWidgets[host]?.kind == .navigationSplitView,
                      let splitPtr = nativePointers[host] {
                let paneHB = isSplitSidebar
                    ? tepui_split_view_get_sidebar_header_bar(splitPtr)
                    : tepui_split_view_get_content_header_bar(splitPtr)
                if let paneHB {
                    hoistedToolbarHost[handle] = host
                    splitViewHoistedToolbars[host, default: (Set(), Set())] = {
                        var current = splitViewHoistedToolbars[host] ?? (Set(), Set())
                        if isSplitSidebar {
                            current.sidebar.insert(handle)
                        } else {
                            current.detail.insert(handle)
                        }
                        return current
                    }()
                    tepui_widget_set_visible(topBar, 0)
                    if hasLeading {
                        tepui_header_bar_pack_start(paneHB, leadingBox)
                    } else {
                        tepui_detach_from_parent(leadingBox)
                    }
                    if hasTrailing {
                        tepui_header_bar_pack_end(paneHB, trailingBox)
                    } else {
                        tepui_detach_from_parent(trailingBox)
                    }
                    if hasPrincipal {
                        tepui_header_bar_set_title_widget(paneHB, principalBox)
                    }
                    updateSplitViewPaneHeaderVisibility(for: host)
                    return
                }
            }
        }

        // Standalone toolbar (or direct AdwToolbarView pane of a NavigationSplitView):
        // pack slots into its own AdwHeaderBar on its AdwToolbarView, showing its pane title if present.
        if let prevHost = hoistedToolbarHost.removeValue(forKey: handle) {
            navStackHoistedToolbars[prevHost]?.remove(handle)
            splitViewHoistedToolbars[prevHost]?.sidebar.remove(handle)
            splitViewHoistedToolbars[prevHost]?.detail.remove(handle)
        }
        let ownNavTitle = resolvedNavigationTitle(for: handle) ?? ""
        if hasLeading {
            tepui_header_bar_pack_start(topBar, leadingBox)
        } else {
            tepui_detach_from_parent(leadingBox)
        }
        if hasTrailing {
            tepui_header_bar_pack_end(topBar, trailingBox)
        } else {
            tepui_detach_from_parent(trailingBox)
        }
        if hasPrincipal {
            tepui_header_bar_set_show_title(topBar, 1)
            tepui_header_bar_set_title_widget(topBar, principalBox)
        } else if !ownNavTitle.isEmpty, let wt = toolbarWindowTitles[handle] {
            tepui_header_bar_set_show_title(topBar, 1)
            tepui_window_title_set_title(wt, ownNavTitle)
            tepui_header_bar_set_title_widget(topBar, wt)
        } else {
            tepui_header_bar_set_title_widget(topBar, nil)
            tepui_header_bar_set_show_title(topBar, 0)
        }
        tepui_widget_set_visible(topBar, (hasTop || !ownNavTitle.isEmpty) ? 1 : 0)
    }

    private func ensureNavigationStackStructure(for handle: WidgetHandle, toolbarView: UnsafeMutablePointer<GtkWidget>) {
        if navStackHeaderBars[handle] != nil && navStackContentBoxes[handle] != nil {
            return
        }
        guard let headerBar = tepui_inline_header_bar_new(),
              let rawWindowTitle = tepui_window_title_new(""),
              let backBtn = tepui_icon_button_new("go-previous-symbolic", "Back"),
              let contentBox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) else {
            return
        }
        let windowTitle = tepui_ref_sink_widget(rawWindowTitle)!
        let titleBox = tepui_ref_sink_widget(tepui_title_box_new(windowTitle))!
        if managesWindowChrome && rootHandle == handle {
            tepui_header_bar_set_show_title_buttons(headerBar, 1, 1)
        }
        tepui_header_bar_set_title_widget(headerBar, titleBox)
        tepui_header_bar_pack_start(headerBar, backBtn)
        tepui_widget_set_visible(backBtn, 0)
        tepui_widget_set_visible(headerBar, 0)

        gtk_widget_set_hexpand(contentBox, 1)
        gtk_widget_set_vexpand(contentBox, 1)

        if let ctx = callbackContexts[handle] {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let sigID = tepui_connect_clicked(backBtn, { raw in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeClick(box.handle)
                }
            }, rawCtx)
            navStackBackSignalIDs[handle] = sigID
        }

        tepui_toolbar_view_add_top_bar(toolbarView, headerBar)
        tepui_toolbar_view_set_content(toolbarView, contentBox)

        navStackHeaderBars[handle] = headerBar
        navStackWindowTitles[handle] = windowTitle
        navStackTitleBoxes[handle] = titleBox
        navStackBackButtons[handle] = backBtn
        navStackContentBoxes[handle] = contentBox
    }

    /// A page has all the room of its tab or navigation, and what doesn't fill it is in the middle.
    private func givePageRoom(_ page: WidgetHandle) {
        guard let ptr = nativePointers[page] else { return }
        gtk_widget_set_hexpand(ptr, 1)
        gtk_widget_set_vexpand(ptr, 1)
        tepui_widget_set_align(ptr, expandsHorizontally(page) ? 0 : 2, expandsVertically(page) ? 0 : 2)
    }

    /// Puts the titles of sections, and what else a sidebar of tabs shows, around its tabs.
    private func placeTabParts(of handle: WidgetHandle, children: [WidgetHandle]) {
        guard let switcher = tabSwitcherBoxes[handle], let props = liveWidgets[handle]?.properties else { return }
        let names = props.tabParts ?? [], count = props.options?.count ?? 0
        // While both change, one is still the old one.
        guard children.count == names.count + 1 || names.isEmpty else { return }
        var parts: [String: UnsafeMutablePointer<GtkWidget>] = [:]
        for (name, child) in zip(names, children.dropFirst()) { parts[name] = nativePointers[child] }
        let sections = (0..<count).map { index in props.tabSections.flatMap { index < $0.count ? $0[index] : nil } ?? "" }
        let actions = (0..<count).map { parts["actions:\($0)"] }
        Self.withCStringArray(sections) { titles in
            tepui_sidebar_tabs_set_sections(switcher, titles, actions, Int32(count))
        }
        let above: [UnsafeMutablePointer<GtkWidget>?] = [parts["toolbar"], parts["header"]].filter { $0 != nil }
        tepui_sidebar_tabs_set_parts(switcher, above, Int32(above.count), parts["footer"], parts["bottomBar"])
    }

    /// The sections of a list are rows of it, which has no spacing of its own.
    private func spaceSections(of list: WidgetHandle) {
        let spacing = liveWidgets[list]?.properties.listSectionSpacing ?? 0
        let sections = (childMap[list] ?? []).filter { liveWidgets[$0]?.kind == .section }
        for section in sections {
            guard let row = nativePointers[section].flatMap({ gtk_widget_get_parent($0) }) else { continue }
            gtk_widget_set_margin_bottom(row, section == sections.last ? 0 : Int32(spacing))
        }
    }

    private func updateNavigationStackHeader(for handle: WidgetHandle) {
        guard let headerBar = navStackHeaderBars[handle],
              let windowTitle = navStackWindowTitles[handle],
              let backBtn = navStackBackButtons[handle] else {
            return
        }
        let props = liveWidgets[handle]?.properties
        let hidesBack = (childMap[handle] ?? []).lazy.compactMap { self.handle(inside: $0, where: { $0.hidesBackButton != nil }) }.first
            .flatMap { liveWidgets[$0]?.properties.hidesBackButton } == true
        let canGoBack = props?.canGoBack == true && !hidesBack
        let childTitle = (childMap[handle] ?? []).lazy.compactMap { self.resolvedNavigationTitle(for: $0) }.first
        let title = (props?.navigationTitle?.isEmpty == false ? props?.navigationTitle : nil) ?? childTitle ?? ""
        tepui_window_title_set_title(windowTitle, title)
        func below(_ matches: @escaping (WidgetProperties) -> Bool) -> WidgetHandle? {
            (childMap[handle] ?? []).lazy.compactMap { self.handle(inside: $0, where: matches) }.first
        }
        let subtitle = below { $0.navigationSubtitle?.isEmpty == false }.flatMap { liveWidgets[$0]?.properties.navigationSubtitle }
        tepui_window_title_set_subtitle(windowTitle, subtitle ?? "")
        setSurfaceClass(below { $0.barBackground != nil }, "bar", on: headerBar, of: handle)
        let alignment = below { $0.titleAlignment != nil }.flatMap { liveWidgets[$0]?.properties.titleAlignment }
        tepui_title_box_set_leading(navStackTitleBoxes[handle], alignment == "leading" ? 1 : 0)
        tepui_widget_set_visible(backBtn, canGoBack ? 1 : 0)

        var hasHoistedTopItems = false
        for tb in navStackHoistedToolbars[handle] ?? [] {
            let l = toolbarLeadingBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            let p = toolbarPrincipalBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            let t = toolbarTrailingBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            let m = toolbarTitleMenuBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            if l || p || t || m {
                hasHoistedTopItems = true
                break
            }
        }
        let hidesNavBar = below { $0.navigationBarHidden == true } != nil
        let showHeader = !hidesNavBar && (canGoBack || !title.isEmpty || hasHoistedTopItems || (managesWindowChrome && rootHandle == handle))
        tepui_widget_set_visible(headerBar, showHeader ? 1 : 0)
    }

    private func paneHidesNavigationBar(under handle: WidgetHandle, depth: Int = 0) -> Bool {
        guard depth < 64, let descriptor = liveWidgets[handle] else { return false }
        if descriptor.properties.navigationBarHidden == true { return true }
        switch descriptor.kind {
        case .navigationStack, .navigationSplitView, .tabView:
            return false
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
            if let base = childMap[handle]?.first {
                return paneHidesNavigationBar(under: base, depth: depth + 1)
            }
            return false
        default:
            for child in childMap[handle] ?? [] {
                if paneHidesNavigationBar(under: child, depth: depth + 1) {
                    return true
                }
            }
            return false
        }
    }

    private func splitPaneHasHoistedTopItems(host: WidgetHandle, isSidebar: Bool) -> Bool {
        let hoisted = splitViewHoistedToolbars[host]
        let set = isSidebar ? (hoisted?.sidebar ?? []) : (hoisted?.detail ?? [])
        for tb in set {
            let l = toolbarLeadingBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            let p = toolbarPrincipalBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            let t = toolbarTrailingBoxes[tb].map { tepui_box_child_count($0) > 0 } ?? false
            if l || p || t { return true }
        }
        return false
    }

    private func updateSplitViewPaneHeaderVisibility(for splitHandle: WidgetHandle) {
        guard let splitPtr = nativePointers[splitHandle] else { return }
        let splitOwnsWindowChrome = managesWindowChrome && rootContainsNavigationChrome()
        let nested = splitPaneNestedNavHandled[splitHandle] ?? (false, false)
        let kids = childMap[splitHandle] ?? []
        let detailOnly = liveWidgets[splitHandle]?.properties.columnVisibility == "detailOnly" && kids.count == 1

        if !detailOnly, let sidebarRoot = kids.first,
           let sidebarHB = tepui_split_view_get_sidebar_header_bar(splitPtr) {
            let title = resolvedNavigationTitle(for: sidebarRoot) ?? ""
            let hiddenByMod = paneHidesNavigationBar(under: sidebarRoot)
            let hasHoisted = splitPaneHasHoistedTopItems(host: splitHandle, isSidebar: true)
            let show = !nested.sidebar && !hiddenByMod && (splitOwnsWindowChrome || !title.isEmpty || hasHoisted)
            tepui_widget_set_visible(sidebarHB, show ? 1 : 0)
        }

        let detailRoot: WidgetHandle? = if detailOnly {
            kids.first
        } else if kids.count >= 3 {
            kids[2]
        } else if kids.count > 1 {
            kids[1]
        } else {
            nil
        }
        if let detailRoot, let contentHB = tepui_split_view_get_content_header_bar(splitPtr) {
            let title = resolvedNavigationTitle(for: detailRoot) ?? ""
            let hiddenByMod = paneHidesNavigationBar(under: detailRoot)
            let hasHoisted = splitPaneHasHoistedTopItems(host: splitHandle, isSidebar: false)
            let show = !nested.detail && !hiddenByMod && (splitOwnsWindowChrome || !title.isEmpty || hasHoisted)
            tepui_widget_set_visible(contentHB, show ? 1 : 0)
        }
    }

    private func resolvedNavigationTitle(for handle: WidgetHandle, depth: Int = 0) -> String? {
        guard depth < 64, let descriptor = liveWidgets[handle] else { return nil }
        if let opacity = descriptor.properties.opacity, opacity <= 0.001 {
            return nil
        }
        if let title = descriptor.properties.navigationTitle, !title.isEmpty {
            return title
        }
        switch descriptor.kind {
        case .navigationStack, .navigationSplitView, .tabView:
            return nil
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
            if let base = childMap[handle]?.first {
                return resolvedNavigationTitle(for: base, depth: depth + 1)
            }
            return nil
        default:
            for child in childMap[handle] ?? [] {
                if let found = resolvedNavigationTitle(for: child, depth: depth + 1) {
                    return found
                }
            }
            return nil
        }
    }

    private func refreshAncestorNavigationChrome(from handle: WidgetHandle) {
        var current: WidgetHandle? = handle
        var hops = 0
        while let ancestor = current, hops < 64 {
            hops += 1
            guard let kind = liveWidgets[ancestor]?.kind else { break }
            if kind == .navigationStack {
                updateNavigationStackHeader(for: ancestor)
            } else if kind == .navigationSplitView,
                      let splitPtr = nativePointers[ancestor] {
                let kids = childMap[ancestor] ?? []
                if liveWidgets[ancestor]?.properties.columnVisibility == "detailOnly", kids.count == 1 {
                    let detailTitle = resolvedNavigationTitle(for: kids[0]) ?? ""
                    tepui_split_view_update_titles(splitPtr, "", detailTitle)
                } else if kids.count >= 3 {
                    let sidebarTitle = resolvedNavigationTitle(for: kids[0]) ?? ""
                    let detailTitle = resolvedNavigationTitle(for: kids[2]) ?? resolvedNavigationTitle(for: kids[1]) ?? ""
                    tepui_split_view_update_titles(splitPtr, sidebarTitle, detailTitle)
                } else {
                    let sidebarTitle = kids.count > 0 ? resolvedNavigationTitle(for: kids[0]) : nil
                    let detailTitle = kids.count > 1 ? resolvedNavigationTitle(for: kids[1]) : nil
                    tepui_split_view_update_titles(splitPtr, sidebarTitle ?? "", detailTitle ?? "")
                }
                updateSplitViewPaneHeaderVisibility(for: ancestor)
                break
            }
            current = parentMap[ancestor]
        }
    }

    private func resolvePictureTargetSize(for handle: WidgetHandle, props: WidgetProperties) -> (Int32, Int32) {
        // Without `.resizable()` a frame only makes room around the image.
        guard props.isOn == true else { return (0, 0) }
        if let w = props.frame?.width ?? props.frame?.maxWidth, w.isFinite, w > 0 {
            let h = (props.frame?.height ?? props.frame?.maxHeight).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            return (Int32(w.rounded()), Int32((h ?? 0).rounded()))
        }
        if let h = props.frame?.height ?? props.frame?.maxHeight, h.isFinite, h > 0 {
            return (0, Int32(h.rounded()))
        }
        var current = parentMap[handle]
        var hops = 0
        while let ancestor = current, hops < 4 {
            hops += 1
            if let f = liveWidgets[ancestor]?.properties.frame {
                let fw = (f.width ?? f.maxWidth).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
                let fh = (f.height ?? f.maxHeight).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
                if fw != nil || fh != nil {
                    return (Int32((fw ?? 0).rounded()), Int32((fh ?? 0).rounded()))
                }
            }
            current = parentMap[ancestor]
        }
        return (0, 0)
    }

    /// Whether the image has caps or tiles, stretches without smoothing, or is a shape in the foreground color.
    private func drawsResized(_ props: WidgetProperties) -> Bool {
        props.isTemplateImage == true || props.isOn == true && (props.imageResizing != nil || props.imageInterpolation == "none")
    }

    private func showResized(_ props: WidgetProperties, in picture: UnsafeMutablePointer<GtkWidget>) -> Bool {
        guard drawsResized(props) else { return false }
        let resizing = props.imageResizing ?? ImageResizing()
        let path: String? = switch props.imageSource {
        case .filePath(let path): path
        case .named(let name): Self.resolveNamedImagePath(name)
        default: nil
        }
        let caps = [resizing.top, resizing.leading, resizing.bottom, resizing.trailing]
        let part = [resizing.x, resizing.y, resizing.width, resizing.height]
        return (props.imageData ?? Data()).withUnsafeBytes { data in
            tepui_picture_set_resized(
                picture, path, data.bindMemory(to: UInt8.self).baseAddress, gsize(data.count), props.imagePointWidth ?? 0,
                caps, part, resizing.scale, resizing.isTiled ? 1 : 0, props.imageInterpolation == "none" ? 0 : 1,
                props.isTemplateImage == true ? 1 : 0
            ) != 0
        }
    }

    private func refreshScaledPicturesRecursively(under handle: WidgetHandle, depth: Int = 0) {
        guard depth < 6, let desc = liveWidgets[handle] else { return }
        if desc.kind == .image, let ptr = nativePointers[handle] {
            let typeName = String(cString: tepui_widget_get_type_name(ptr))
            if typeName == "GtkPicture", !drawsResized(desc.properties) {
                let (tw, th) = resolvePictureTargetSize(for: handle, props: desc.properties)
                if tw > 0 || th > 0 {
                    if let rawData = desc.properties.imageData, !rawData.isEmpty {
                        rawData.withUnsafeBytes { rawBuf in
                            if let base = rawBuf.bindMemory(to: UInt8.self).baseAddress {
                                _ = tepui_picture_set_from_bytes_scaled(ptr, base, gsize(rawBuf.count), tw, th)
                            }
                        }
                    } else if case .filePath(let path) = desc.properties.imageSource {
                        _ = tepui_picture_set_from_file_scaled(ptr, path, tw, th)
                    } else if case .named(let name) = desc.properties.imageSource {
                        let resolved = Self.resolveNamedImagePath(name)
                        _ = tepui_picture_set_from_file_scaled(ptr, resolved, tw, th)
                    }
                }
            }
            return
        }
        for child in childMap[handle] ?? [] {
            refreshScaledPicturesRecursively(under: child, depth: depth + 1)
        }
    }

    /// Computes the horizontal width cap for a `.text` widget, either from its own finite
    /// `.frame(width:/maxWidth:)` or by walking up enclosing layout containers (such as fixed-width
    /// cards, buttons, stacks, or custom layout columns) and subtracting intermediate padding,
    /// borders, and horizontal-stack sibling reservations.
    private func resolvedTextWidthLimit(for handle: WidgetHandle, props: WidgetProperties) -> Double {
        guard props.fixedSizeHorizontal != true else { return 0 }
        if let limit = props.frame?.width ?? props.frame?.maxWidth, limit.isFinite, limit > 0 {
            let padding = props.paddingInsideFrame == true ? (props.padding?.leading ?? 0) + (props.padding?.trailing ?? 0) : 0
            return max(1, (limit - Double(padding)).rounded(.down))
        }

        let isShrinkableSingleLine = props.lineLimit == 1
            && (props.minimumScaleFactor.map { $0 > 0 && $0 < 1 } ?? false)
        var inset = Double((props.padding?.leading ?? 0) + (props.padding?.trailing ?? 0))
        if let bw = props.borderWidth, bw > 0 {
            inset += 2.0 * bw
        }

        var child = handle
        var current = parentMap[handle]
        while let ancestor = current, let ancDesc = liveWidgets[ancestor] {
            let ancProps = ancDesc.properties
            switch ancDesc.kind {
            case .scrollView:
                // Never clamp text inside a horizontal ScrollView, and do not climb above a ScrollView.
                return 0
            case .hStack:
                let siblings = childMap[ancestor] ?? []
                let spacing = Double(ancProps.spacing ?? 8) * Double(max(0, siblings.count - 1))
                var siblingReserved = 0.0
                var hasFlexibleSibling = false
                for sibling in siblings where sibling != child {
                    guard let sibDesc = liveWidgets[sibling] else { continue }
                    let sibProps = sibDesc.properties
                    if sibDesc.kind == .spacer {
                        if let minW = sibProps.frame?.minWidth, minW.isFinite, minW > 0 {
                            siblingReserved += Double(minW).rounded(.up)
                        }
                        continue
                    }
                    if let sw = sibProps.frame?.width ?? sibProps.frame?.minWidth, sw.isFinite, sw > 0 {
                        siblingReserved += Double(sw).rounded(.up)
                        if sibProps.paddingInsideFrame != true,
                           sibProps.paddingInsideBackground != true,
                           let sibPad = sibProps.padding {
                            siblingReserved += Double(sibPad.leading + sibPad.trailing)
                        }
                        continue
                    }
                    if sibDesc.kind == .image {
                        siblingReserved += 16.0
                        if let sibPad = sibProps.padding {
                            siblingReserved += Double(sibPad.leading + sibPad.trailing)
                        }
                        continue
                    }
                    if !isShrinkableSingleLine {
                        hasFlexibleSibling = true
                        break
                    }
                    if sibProps.paddingInsideFrame != true,
                       sibProps.paddingInsideBackground != true,
                       let sibPad = sibProps.padding {
                        siblingReserved += Double(sibPad.leading + sibPad.trailing)
                    }
                }
                if hasFlexibleSibling {
                    return 0
                }
                inset += spacing + siblingReserved
            case .vStack, .zStack, .button, .navigationLink, .link, .group, .groupBox:
                break
            default:
                return 0
            }

            if let limit = ancProps.frame?.width ?? ancProps.frame?.maxWidth, limit.isFinite, limit > 0 {
                if ancProps.paddingInsideFrame == true || ancProps.paddingInsideBackground == true,
                   let pad = ancProps.padding {
                    inset += Double(pad.leading + pad.trailing)
                }
                if let bw = ancProps.borderWidth, bw > 0 {
                    inset += 2.0 * bw
                }
                return max(1, (limit - inset).rounded(.down))
            }

            if let pad = ancProps.padding {
                inset += Double(pad.leading + pad.trailing)
            }
            if let bw = ancProps.borderWidth, bw > 0 {
                inset += 2.0 * bw
            }
            child = ancestor
            current = parentMap[ancestor]
        }
        return 0
    }

    private func hasFiniteWidthConstraint(atOrAbove handle: WidgetHandle) -> Bool {
        var current: WidgetHandle? = handle
        while let node = current, let desc = liveWidgets[node] {
            if desc.kind == .scrollView { return false }
            if let limit = desc.properties.frame?.width ?? desc.properties.frame?.maxWidth,
               limit.isFinite, limit > 0 {
                return true
            }
            switch desc.kind {
            case .vStack, .hStack, .zStack, .button, .navigationLink, .link, .group, .groupBox:
                current = parentMap[node]
            default:
                return false
            }
        }
        return false
    }

    private func refreshConstrainedTextFit(in parent: WidgetHandle) {
        for child in childMap[parent] ?? [] {
            guard let childDesc = liveWidgets[child] else { continue }
            switch childDesc.kind {
            case .text:
                guard let childPtr = nativePointers[child] else { continue }
                let widest = resolvedTextWidthLimit(for: child, props: childDesc.properties)
                let minScale = childDesc.properties.lineLimit == 1 ? (childDesc.properties.minimumScaleFactor ?? 1) : 1
                tepui_label_set_fit(childPtr, minScale, Int32(widest.rounded(.down)))
            case .vStack, .hStack, .zStack, .button, .navigationLink, .link, .group, .groupBox:
                refreshConstrainedTextFit(in: child)
            default:
                break
            }
        }
    }

    private func collectButtonHandles(from handles: [WidgetHandle]) -> [WidgetHandle] {
        var result: [WidgetHandle] = []
        for h in handles {
            if liveWidgets[h]?.kind == .button {
                result.append(h)
            } else if let kids = childMap[h], !kids.isEmpty {
                result.append(contentsOf: collectButtonHandles(from: kids))
            }
        }
        return result
    }

    /// The fields, toggles and other controls of an alert, which are between its text and its buttons.
    private func collectControls(from handles: [WidgetHandle]) -> [WidgetHandle] {
        handles.flatMap { handle -> [WidgetHandle] in
            switch liveWidgets[handle]?.kind {
            case .textField, .secureField, .textEditor, .toggle, .picker, .slider, .stepper, .datePicker, .progress: [handle]
            case .button, nil: []
            default: collectControls(from: childMap[handle] ?? [])
            }
        }
    }

    private func extractFirstText(in handles: [WidgetHandle]) -> String? {
        for h in handles {
            if let text = liveWidgets[h]?.properties.text, !text.isEmpty {
                return text
            }
            if let kids = childMap[h], !kids.isEmpty, let nested = extractFirstText(in: kids) {
                return nested
            }
        }
        return nil
    }

    private func dismissPresentedDialog(for handle: WidgetHandle, programmatic: Bool) {
        guard let dialog = presentedDialogs.removeValue(forKey: handle) else {
            presentedAlertButtonMap.removeValue(forKey: handle)
            presentedAlertOrderedLabels.removeValue(forKey: handle)
            return
        }
        if programmatic {
            programmaticallyClosingPresentations.insert(handle)
        }
        if let sig = presentedDialogClosedSignals.removeValue(forKey: handle) {
            tepui_disconnect_handler(dialog, sig)
        }
        if let sig = presentedAlertResponseSignals.removeValue(forKey: handle) {
            tepui_disconnect_handler(dialog, sig)
        }
        tepui_adw_dialog_force_close(dialog)
        if liveWidgets[handle]?.kind == .sheet {
            tepui_adw_dialog_set_child(dialog, nil)
        }
        tepui_adw_dialog_unref(dialog)
        presentedAlertButtonMap.removeValue(forKey: handle)
        presentedAlertOrderedLabels.removeValue(forKey: handle)
        if programmatic {
            programmaticallyClosingPresentations.remove(handle)
        }
    }

    /// Asks for the content of a menu or of swipe actions when they open, if it isn't there yet.
    private func syncOpening(of handle: WidgetHandle, _ widget: UnsafeMutablePointer<GtkWidget>) {
        guard let descriptor = liveWidgets[handle] else { return }
        let connect = descriptor.kind == .contextMenu ? tepui_context_menu_set_opens : tepui_swipe_actions_set_opens
        guard descriptor.properties.fillsWhenOpened == true, let ctx = callbackContexts[handle] else { return connect(widget, nil, nil) }
        connect(widget, { raw in
            guard let raw else { return }
            let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { box.backend?.handleNativeBoolChange(box.handle, isOn: true) }
        }, Unmanaged.passUnretained(ctx).toOpaque())
    }

    private func syncPresentation(for handle: WidgetHandle) {
        guard let descriptor = liveWidgets[handle],
              let hostPtr = nativePointers[handle] else {
            return
        }
        let children = childMap[handle] ?? []
        switch descriptor.kind {
        case .sheet:
            let isPresented = descriptor.properties.isPresented == true
            guard isPresented, children.count >= 2, let sheetPtr = nativePointers[children[1]] else {
                dismissPresentedDialog(for: handle, programmatic: true)
                return
            }
            let title = resolvedNavigationTitle(for: children[1]) ?? ""
            let sheetKind = liveWidgets[children[1]]?.kind
            let hasOwnHeader = (sheetKind == .navigationStack || sheetKind == .navigationSplitView)
            if let existing = presentedDialogs[handle] {
                title.withCString { tepui_adw_dialog_set_chrome_child(existing, $0, sheetPtr, hasOwnHeader ? 1 : 0) }
                syncSheetClosing(for: handle)
                return
            }
            let size = sheetSize(for: children[1])
            guard let dialog = title.withCString({ tepui_adw_dialog_new($0, size.width, size.height) }) else { return }
            title.withCString { tepui_adw_dialog_set_chrome_child(dialog, $0, sheetPtr, hasOwnHeader ? 1 : 0) }
            if let ctx = callbackContexts[handle] {
                let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
                let closedSig = tepui_adw_dialog_connect_closed(dialog, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativePresentationClosed(box.handle)
                    }
                }, rawCtx)
                presentedDialogClosedSignals[handle] = closedSig
            }
            presentedDialogs[handle] = dialog
            syncSheetClosing(for: handle)
            tepui_adw_dialog_present(dialog, hostPtr)

        case .alert, .confirmationDialog:
            let isPresented = descriptor.properties.isPresented == true
            guard isPresented, children.count >= 2 else {
                dismissPresentedDialog(for: handle, programmatic: true)
                return
            }
            if presentedDialogs[handle] != nil {
                return
            }
            let heading = descriptor.properties.alertTitle ?? ""
            let trailingChildren = Array(children.dropFirst())
            let fallbackBody = extractFirstText(in: trailingChildren) ?? ""
            let body = descriptor.properties.alertMessage ?? fallbackBody
            guard let dialog = heading.withCString({ hPtr in
                body.withCString { bPtr in
                    tepui_adw_alert_dialog_new(hPtr, bPtr)
                }
            }) else { return }

            let controls = collectControls(from: trailingChildren).map { nativePointers[$0] }
            if !controls.isEmpty {
                controls.withUnsafeBufferPointer { tepui_adw_alert_dialog_set_controls(dialog, $0.baseAddress, Int32($0.count)) }
            }
            let actionButtons = collectButtonHandles(from: trailingChildren)
            // GNOME HIG order: cancel buttons first, regular actions next, destructive actions last.
            let cancelButtons = actionButtons.filter { liveWidgets[$0]?.properties.buttonRole == "cancel" }
            let normalButtons = actionButtons.filter {
                let role = liveWidgets[$0]?.properties.buttonRole
                return role != "cancel" && role != "destructive"
            }
            let destructiveButtons = actionButtons.filter { liveWidgets[$0]?.properties.buttonRole == "destructive" }
            let orderedButtons = cancelButtons + normalButtons + destructiveButtons

            var btnMap: [String: WidgetHandle] = [:]
            var orderedEntries: [(id: String, label: String)] = []
            if orderedButtons.isEmpty {
                let okID = "__tepui_ok__"
                tepui_adw_alert_dialog_add_response(dialog, okID, "OK", 0)
                orderedEntries.append((id: okID, label: "OK"))
            } else {
                for btnHandle in orderedButtons {
                    let id = "btn-\(btnHandle.rawValue)"
                    let props = liveWidgets[btnHandle]?.properties
                    let label = props?.title ?? extractFirstText(in: childMap[btnHandle] ?? []) ?? "OK"
                    let appearance: Int32
                    if props?.buttonRole == "destructive" {
                        appearance = 2
                    } else if props?.buttonStyleName == "borderedProminent" || props?.buttonStyleName == "glassProminent" {
                        appearance = 1
                    } else {
                        appearance = 0
                    }
                    id.withCString { idPtr in
                        label.withCString { lblPtr in
                            tepui_adw_alert_dialog_add_response(dialog, idPtr, lblPtr, appearance)
                            tepui_adw_alert_dialog_set_response_enabled(dialog, idPtr, props?.isDisabled == true ? 0 : 1)
                        }
                    }
                    btnMap[id] = btnHandle
                    orderedEntries.append((id: id, label: label))
                }
            }
            // Escape emits "__tepui_escape__" so it dismisses isPresented without firing any action button.
            tepui_adw_alert_dialog_set_close_response(dialog, "__tepui_escape__")
            // Return in a field is a click on the button that isn't for cancelling.
            if !controls.isEmpty, let button = normalButtons.last {
                tepui_adw_alert_dialog_set_default_response(dialog, "btn-\(button.rawValue)")
            }

            if let ctx = callbackContexts[handle] {
                let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
                let respSig = tepui_adw_alert_dialog_connect_response(dialog, { raw, cResp in
                    guard let raw else { return }
                    let resp = cResp.map { String(cString: $0) } ?? ""
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeAlertResponse(box.handle, responseID: resp)
                    }
                }, rawCtx)
                presentedAlertResponseSignals[handle] = respSig

                let closedSig = tepui_adw_dialog_connect_closed(dialog, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativePresentationClosed(box.handle)
                    }
                }, rawCtx)
                presentedDialogClosedSignals[handle] = closedSig
            }

            presentedDialogs[handle] = dialog
            presentedAlertButtonMap[handle] = btnMap
            presentedAlertOrderedLabels[handle] = orderedEntries
            tepui_adw_dialog_present(dialog, hostPtr)

        case .popover:
            let pop: UnsafeMutablePointer<GtkWidget>
            if let existing = presentedPopovers[handle] {
                pop = existing
            } else if let created = tepui_popover_new_for_parent(hostPtr) {
                if let ctx = callbackContexts[handle] {
                    let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
                    let closedSig = tepui_popover_connect_closed(created, { raw in
                        guard let raw else { return }
                        let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                        MainActor.assumeIsolated {
                            box.backend?.handleNativePresentationClosed(box.handle)
                        }
                    }, rawCtx)
                    presentedPopoverClosedSignals[handle] = closedSig
                }
                tepui_popover_stays(created)
                presentedPopovers[handle] = created
                pop = created
            } else {
                return
            }

            let isPresented = descriptor.properties.isPresented == true
            if isPresented, children.count >= 2, let popChild = nativePointers[children[1]] {
                tepui_popover_set_child(pop, popChild)
                if descriptor.properties.textFieldStyleName == "suggestions" { tepui_popover_suggest(pop) }
                tepui_popover_popup(pop)
            } else {
                programmaticallyClosingPresentations.insert(handle)
                tepui_suggestions_return_focus(pop)
                tepui_popover_popdown(pop)
                tepui_popover_set_child(pop, nil)
                programmaticallyClosingPresentations.remove(handle)
            }

        case .contextMenu:
            syncOpening(of: handle, hostPtr)
            if descriptor.properties.fillsWhenOpened == true {
                return tepui_attach_context_menu_gesture(hostPtr, presentedPopovers[handle])
            }
            let pop: UnsafeMutablePointer<GtkWidget>
            if let existing = presentedPopovers[handle] {
                pop = existing
            } else if let created = tepui_popover_new_for_parent(hostPtr) {
                tepui_attach_context_menu_gesture(hostPtr, created)
                presentedPopovers[handle] = created
                pop = created
            } else {
                return
            }
            let menuHandles = Array(children.dropFirst())
            if menuHandles.count == 1, let onlyChild = nativePointers[menuHandles[0]] {
                tepui_popover_set_child(pop, onlyChild)
            } else if menuHandles.count > 1, let menuBox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4) {
                let menuPtrs: [UnsafeMutablePointer<GtkWidget>?] = menuHandles.map { nativePointers[$0] }
                menuPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(menuBox, buf.baseAddress, Int32(buf.count))
                }
                tepui_popover_set_child(pop, menuBox)
            } else {
                tepui_popover_set_child(pop, nil)
            }

        default:
            break
        }
    }
    #endif

    // MARK: - Live Linux GTK4 + libadwaita C Interop

    #if os(Linux) && canImport(CGTK4Adwaita)
    nonisolated static func escapedForMarkup(_ text: String) -> String {
        var escaped = ""
        for character in text {
            switch character {
            case "&": escaped += "&amp;"
            case "<": escaped += "&lt;"
            case ">": escaped += "&gt;"
            case "\"": escaped += "&quot;"
            case "'": escaped += "&#39;"
            default: escaped.append(character)
            }
        }
        return escaped
    }

    /// Pango knows colors, but not the theme's names for them.
    private func pangoColor(_ color: ColorValue, role: GTK4StyleRenderer.ColorRole, in widget: UnsafeMutablePointer<GtkWidget>) -> (hex: String?, alpha: Double) {
        let name: String? = switch color.semantic {
        case .primary, .secondary, .tertiary: role == .foreground ? nil : "window_fg_color"
        case .accent: role == .background ? "accent_bg_color" : "accent_color"
        case .background: "window_bg_color"
        case .secondaryBackground: "view_bg_color"
        case .tertiaryBackground: "card_bg_color"
        case .material: "headerbar_bg_color"
        default: ""
        }
        let alpha = switch color.semantic {
        case .secondary: min(1, 0.55 * (color.opacity / 0.7))
        case .tertiary: min(color.opacity, 0.38)
        default: color.opacity
        }
        guard let name else { return (nil, alpha) }
        var buffer = [CChar](repeating: 0, count: 8)
        if !name.isEmpty, tepui_widget_lookup_color(widget, name, &buffer) != 0 {
            return (String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self), alpha)
        }
        let parts = [color.red, color.green, color.blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return (String(format: "#%02x%02x%02x", parts[0], parts[1], parts[2]), alpha)
    }

    /// In percent of the usual size, as in libadwaita's classes for them.
    private static func sizeAndWeight(of style: Font.TextStyle) -> (Int, Int) {
        switch style {
        case .largeTitle: (181, 800)
        case .title: (136, 800)
        case .title2: (136, 700)
        case .title3: (118, 700)
        case .headline: (100, 700)
        case .body, .callout, .subheadline: (100, 400)
        case .footnote, .caption, .caption2: (82, 400)
        }
    }

    /// The styles of a text that is edited.
    private func style(_ view: UnsafeMutablePointer<GtkWidget>, with runs: [TextRun]) {
        var start: Int32 = 0
        for run in runs {
            // GTK counts in code points here.
            let end = start + Int32(run.text.unicodeScalars.count)
            defer { start = end }
            let own = run.textStyle.map(Self.sizeAndWeight(of:))
            let (color, alpha) = pangoColor(run.foregroundColor ?? (run.link == nil ? Color.primary.value : Color.accentColor.value), role: .foreground, in: view)
            let hasColor = run.foregroundColor != nil || run.link != nil
            let (background, backgroundAlpha) = run.backgroundColor.map { pangoColor($0, role: .background, in: view) } ?? (nil, 1)
            tepui_text_view_add_style(
                view, start, end, Double(own?.0 ?? 0) / 100, own == nil ? GTK4StyleRenderer.typographicPoints((run.pointSize ?? 0) * textZoomScale) : 0,
                run.weight.map { Int32(GTK4StyleRenderer.cssFontWeight($0)) ?? 0 } ?? Int32(own?.1 ?? 0),
                run.isItalic.map { $0 ? 1 : 0 } ?? -1, run.isMonospaced == true ? 1 : 0, run.isUnderlined == true || run.link != nil ? 1 : 0,
                run.isStruckThrough == true ? 1 : 0, hasColor ? color : nil, alpha, background, backgroundAlpha, run.tracking ?? 0, run.baselineOffset ?? 0)
        }
    }

    private func pangoMarkup(for runs: [TextRun], in widget: UnsafeMutablePointer<GtkWidget>) -> String {
        runs.map { run in
            var attributes: [String] = []
            func points(_ value: Double) -> Int { Int((value * 1024).rounded()) }
            if let style = run.textStyle {
                let (size, weight) = Self.sizeAndWeight(of: style)
                if size != 100 { attributes.append("size='\(size)%'") }
                if run.weight == nil { attributes.append("weight='\(weight)'") }
            } else if let size = run.pointSize {
                attributes.append("size='\(points(GTK4StyleRenderer.typographicPoints(size * textZoomScale)))'")
            }
            if let weight = run.weight { attributes.append("weight='\(GTK4StyleRenderer.cssFontWeight(weight))'") }
            if let isItalic = run.isItalic { attributes.append("style='\(isItalic ? "italic" : "normal")'") }
            if run.isMonospaced == true { attributes.append("face='monospace'") }
            if run.isSerif == true { attributes.append("face='serif'") }
            if let width = run.fontWidth { attributes.append("stretch='\(pangoStretch(width))'") }
            if run.isUnderlined == true { attributes.append("underline='single'") }
            if run.isStruckThrough == true { attributes.append("strikethrough='true'") }
            if let tracking = run.tracking { attributes.append("letter_spacing='\(points(tracking))'") }
            if let offset = run.baselineOffset { attributes.append("rise='\(points(offset))'") }
            if let color = run.foregroundColor {
                let (hex, alpha) = pangoColor(color, role: .foreground, in: widget)
                if let hex { attributes.append("fgcolor='\(hex)'") }
                if alpha < 0.999 { attributes.append("fgalpha='\(max(1, Int(alpha * 100)))%'") }
            }
            if let color = run.backgroundColor {
                let (hex, alpha) = pangoColor(color, role: .background, in: widget)
                if let hex { attributes.append("bgcolor='\(hex)'") }
                if alpha < 0.999 { attributes.append("bgalpha='\(max(1, Int(alpha * 100)))%'") }
            }
            let text = Self.escapedForMarkup(run.text)
            let styled = attributes.isEmpty ? text : "<span \(attributes.joined(separator: " "))>\(text)</span>"
            return run.link.map { "<a href=\"\(Self.escapedForMarkup($0))\">\(styled)</a>" } ?? styled
        }.joined()
    }

    /// Puts the images of a text where its runs have a stand-in for them.
    private func addImages(of runs: [TextRun], to ptr: UnsafeMutablePointer<GtkWidget>) {
        var start: Int32 = 0
        for run in runs {
            let end = start + Int32(run.text.utf8.count)
            defer { start = end }
            let size = run.pointSize.map { $0 * textZoomScale } ?? 0
            var color: [Double]?
            if let own = run.foregroundColor {
                let (hex, alpha) = pangoColor(own, role: .foreground, in: ptr)
                if let value = hex.flatMap({ Int($0.dropFirst(), radix: 16) }) {
                    color = [Double(value >> 16) / 255, Double(value >> 8 & 255) / 255, Double(value & 255) / 255, alpha]
                }
            }
            switch run.image {
            case .systemSymbol(let name): _ = tepui_label_add_image(ptr, start, end, Self.freedesktopIconName(for: name), nil, size, 0, 0, color)
            case .named(let name): _ = tepui_label_add_image(ptr, start, end, nil, Self.resolveNamedImagePath(name), size, run.imageSize?.width ?? 0, run.imageSize?.height ?? 0, nil)
            case .filePath(let path): _ = tepui_label_add_image(ptr, start, end, nil, path, size, run.imageSize?.width ?? 0, run.imageSize?.height ?? 0, nil)
            case .url, .data, nil: break
            }
        }
    }

    /// For tests: presses a link in a text, as the user would.
    public func livePressLink(_ link: String, in handle: WidgetHandle) {
        if let ptr = nativePointers[handle] { tepui_label_activate_link(ptr, link) }
    }

    /// For tests: how wide a part of a text is drawn, by its place in UTF-8.
    public func liveTextWidth(of handle: WidgetHandle, bytes: Range<Int>) -> Double {
        nativePointers[handle].map { tepui_label_get_text_width($0, Int32(bytes.lowerBound), Int32(bytes.upperBound)) } ?? 0
    }

    private func allocateNativeWidget(for descriptor: WidgetDescriptor) -> UnsafeMutablePointer<GtkWidget>? {
        switch descriptor.kind {
        case .text:
            return gtk_label_new(descriptor.properties.text ?? "")
        case .button:
            return gtk_button_new_with_label(descriptor.properties.title ?? "")
        case .toggle:
            switch descriptor.properties.toggleStyleName {
            case "checkbox":
                return gtk_check_button_new_with_label(descriptor.properties.title ?? "")
            case "button":
                return gtk_toggle_button_new_with_label(descriptor.properties.title ?? "")
            default:
                return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8)
            }
        case .textField:
            let entry = gtk_entry_new()
            if let entry {
                gtk_widget_set_hexpand(entry, 1)
            }
            return entry
        case .secureField:
            let entry = gtk_password_entry_new()
            if let entry {
                gtk_widget_set_hexpand(entry, 1)
                tepui_password_entry_configure(entry, descriptor.properties.placeholder)
            }
            return entry
        case .textEditor:
            return tepui_text_editor_new()
        case .slider:
            let lo = descriptor.properties.rangeLower ?? 0
            let hi = descriptor.properties.rangeUpper ?? 1
            let step = descriptor.properties.stepValue ?? ((hi - lo) / 100.0)
            return gtk_scale_new_with_range(GTK_ORIENTATION_HORIZONTAL, lo, hi, max(0.001, step))
        case .stepper:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8)
        case .link:
            return gtk_link_button_new_with_label(
                descriptor.properties.urlString ?? "https://example.com",
                descriptor.properties.title ?? ""
            )
        case .image:
            let props = descriptor.properties
            let usePicture: Bool
            if props.imageData != nil || props.imageContentMode != nil {
                usePicture = true
            } else if case .filePath = props.imageSource {
                usePicture = true
            } else if case .named = props.imageSource {
                usePicture = true
            } else {
                usePicture = false
            }
            if usePicture {
                return tepui_picture_new()
            }
            let icon = Self.freedesktopIconName(for: props.systemImage ?? "")
            return gtk_image_new_from_icon_name(icon)
        case .progress:
            if descriptor.properties.progressViewStyleName == "linear"
                || (descriptor.properties.progressViewStyleName != "circular" && descriptor.properties.doubleValue != nil) {
                return gtk_progress_bar_new()
            }
            if let title = descriptor.properties.title, !title.isEmpty {
                return title.withCString { tepui_progress_box_new($0) }
            }
            let spinner = gtk_spinner_new()
            if let spinner {
                tepui_widget_set_align(spinner, 2, 2)
                tepui_widget_set_size_request(spinner, 24, 24)
                tepui_spinner_start(spinner)
            }
            return spinner
        case .gauge:
            return gtk_level_bar_new()
        case .divider:
            return gtk_separator_new(GTK_ORIENTATION_HORIZONTAL)
        case .spacer:
            // Axis expansion is set by the enclosing HStack/VStack in setChildren.
            let spacer = tepui_stack_box_new(GTK_ORIENTATION_HORIZONTAL, 0)
            if let spacer { tepui_widget_mark_spacer(spacer) }
            return spacer
        case .color, .shape, .linearGradient, .radialGradient:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0)
        case .canvas:
            let area = gtk_drawing_area_new()
            if let area {
                tepui_drawing_area_set_content_size(area, 300, 200)
                gtk_widget_set_hexpand(area, 1)
            }
            return area
        case .webView:
            return tepui_webkit_web_view_new()
        case .videoPlayer:
            return tepui_video_new()
        case .nativeHost:
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) // for what `setNativeView` gives
        case .picker:
            let hasTitle = !(descriptor.properties.title ?? "").isEmpty
            let style = descriptor.properties.pickerStyleName ?? "menu"
            if hasTitle {
                // Inline radio groups stack their title vertically above the option column
                // (matching SwiftUI/GNOME HIG and avoiding GTK 4.14 horizontal-box baseline
                // mismatches when a single-line label sits beside a tall multi-row radio stack).
                return gtk_box_new(
                    style == "inline" ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL,
                    style == "inline" ? 4 : 10
                )
            } else if style == "segmented" {
                return tepui_toggle_group_new()
            } else if style == "inline" {
                return gtk_box_new(GTK_ORIENTATION_VERTICAL, 4)
            }
            return tepui_dropdown_new()
        case .datePicker:
            return tepui_date_picker_new()
        case .colorPicker:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 4)
        case .menu:
            return tepui_menu_button_new(descriptor.properties.title ?? "Menu")
        case .contentUnavailable:
            let page = adw_status_page_new()
            if let page {
                gtk_widget_set_hexpand(page, 1)
                gtk_widget_set_vexpand(page, 1)
            }
            return page
        case .navigationStack, .toolbar:
            return tepui_toolbar_view_new(1)
        case .searchBar:
            let box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6)
            if let box {
                gtk_widget_set_hexpand(box, 1)
                gtk_widget_set_vexpand(box, 1)
            }
            return box
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu:
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)
        case .grid, .lazyVGrid, .lazyHGrid:
            return gtk_grid_new()
        case .vStack, .table:
            let spacing = Int32(descriptor.properties.spacing ?? 8)
            return tepui_stack_box_new(GTK_ORIENTATION_VERTICAL, spacing)
        case .group:
            if descriptor.properties.gestureKind == "geometry" {
                return tepui_geometry_clamp_new()
            }
            let spacing = Int32(descriptor.properties.spacing ?? (descriptor.properties.windowTabs == nil ? 8 : 0))
            return tepui_stack_box_new(GTK_ORIENTATION_VERTICAL, spacing)
        case .form:
            return tepui_form_new()
        case .section:
            return tepui_preferences_group_new()
        case .swipeActions:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6)
        case .inspector:
            return tepui_inspector_new()
        case .tabView:
            // Adaptive container: outer box orientation flips between horizontal (sidebar + content)
            // and vertical (top tab bar + content) according to tabViewStyleName.
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8)
        case .hStack, .gridRow, .tableRow:
            let spacing = Int32(descriptor.properties.spacing ?? 8)
            return tepui_stack_box_new(GTK_ORIENTATION_HORIZONTAL, spacing)
        case .hSplitView:
            return gtk_paned_new(GTK_ORIENTATION_HORIZONTAL)
        case .vSplitView:
            return gtk_paned_new(GTK_ORIENTATION_VERTICAL)
        case .zStack:
            return descriptor.properties.isMask == true ? tepui_mask_stack_new() : tepui_stack_overlay_new()
        case .scrollView:
            let sw = gtk_scrolled_window_new()
            if let sw {
                gtk_widget_set_hexpand(sw, 1)
                gtk_widget_set_vexpand(sw, 1)
            }
            return sw
        case .list:
            return tepui_scrolled_list_new()
        case .disclosureGroup:
            return gtk_expander_new(descriptor.properties.title ?? "")
        case .groupBox:
            return tepui_group_box_new()
        case .navigationSplitView:
            let sv = adw_navigation_split_view_new()
            if let sv {
                gtk_widget_set_hexpand(sv, 1)
                gtk_widget_set_vexpand(sv, 1)
            }
            return sv
        case .navigationLink:
            let link = gtk_button_new_with_label(descriptor.properties.title ?? "")
            tepui_widget_add_css_class(link, "tepui-link")
            return link
        case .window:
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)
        }
    }

    private func applyNativeProperties(
        _ descriptor: WidgetDescriptor,
        handle: WidgetHandle,
        to ptr: UnsafeMutablePointer<GtkWidget>
    ) {
        isApplyingProperties = true
        defer { isApplyingProperties = false }

        let props = descriptor.properties
        if descriptor.kind == .text || descriptor.kind == .image { applyForegroundPaint(props, to: ptr) }
        // The other effects are filters of CSS.
        let drawn = props.colorEffects?.filter { $0.kind == .multiply || $0.kind == .luminanceToAlpha } ?? []
        tepui_widget_set_color_matrix(ptr, drawn.isEmpty ? nil : _ColorEffect.matrix(of: drawn))
        switch descriptor.kind {
        case .text:
            let baseText = props.text ?? ""
            let displayText = if let badge = props.badgeText, !badge.isEmpty {
                "\(baseText) (\(badge))"
            } else {
                baseText
            }
            if let runs = props.textRuns {
                let badge = displayText.dropFirst(baseText.count)
                tepui_label_set_markup(ptr, pangoMarkup(for: runs, in: ptr) + Self.escapedForMarkup(String(badge)))
            } else {
                tepui_label_set_text(ptr, displayText)
            }
            tepui_label_set_letter_spacing(ptr, props.tracking ?? 0)
            if let runs = props.textRuns, runs.contains(where: { $0.image != nil }) { addImages(of: runs, to: ptr) }
            let isShortTrackedLabel = (props.tracking.map { abs($0) > 0.001 } ?? false)
                && props.lineLimit == nil
                && !displayText.contains("\n")
                && displayText.count <= 48
            if (props.lineLimit == 1 && isInsideHorizontalScroll(handle)) || isShortTrackedLabel {
                tepui_label_set_single_line_no_ellipsize(ptr)
            } else {
                tepui_label_set_line_limit(ptr, Int32(props.lineLimit ?? 0))
                tepui_label_set_text_selectable(ptr, props.isTextSelectable == true ? 1 : 0)
                if let mode = props.truncationMode {
                    tepui_label_set_truncation(ptr, mode == .head ? 0 : mode == .middle ? 1 : 2)
                }
            }
            let widest = resolvedTextWidthLimit(for: handle, props: props)
            tepui_label_set_fit(ptr, props.lineLimit == 1 ? props.minimumScaleFactor ?? 1 : 1, Int32(widest.rounded(.down)))
            if props.fixedSizeHorizontal == true || props.fixedSizeVertical == true {
                tepui_label_set_fixed_size(
                    ptr,
                    props.fixedSizeHorizontal == true ? 1 : 0,
                    props.fixedSizeVertical == true ? 1 : 0
                )
            }
            let textAlignCode: Int32 = switch props.textAlignment ?? .leading {
            case .center: 1
            case .trailing: 2
            case .leading: 0
            }
            tepui_label_set_alignment(ptr, textAlignCode)
        case .button, .navigationLink:
            if let title = props.title, !title.isEmpty, (childMap[handle]?.isEmpty ?? true) {
                tepui_button_set_label(ptr, title)
            }
            let isDestructive = props.buttonRole == "destructive"
            let isProminent = props.buttonStyleName == "borderedProminent"
                || props.buttonStyleName == "glassProminent"
                || (props.buttonStyleName == nil && props.buttonRole == "confirm")
            tepui_button_apply_style(ptr, isProminent ? 1 : 0, isDestructive ? 1 : 0)
            if descriptor.kind == .navigationLink || props.buttonStyleName == "plain" || props.buttonStyleName == "borderless" {
                tepui_widget_add_css_class(ptr, "flat")
            }
            for size in ControlSize.allCases where size != .regular {
                if props.controlSize == size {
                    tepui_widget_add_css_class(ptr, "tepui-size-\(size.rawValue)")
                } else {
                    tepui_widget_remove_css_class(ptr, "tepui-size-\(size.rawValue)")
                }
            }
            if props.buttonStyleName == "plain" {
                tepui_widget_add_css_class(ptr, "tepui-btn-plain")
            } else {
                tepui_widget_remove_css_class(ptr, "tepui-btn-plain")
            }
            if props.isSelected == true {
                tepui_widget_add_css_class(ptr, "accent")
            } else {
                tepui_widget_remove_css_class(ptr, "accent")
            }
        case .link:
            if let url = props.urlString, !url.isEmpty {
                tepui_link_button_set_uri(ptr, url)
            }
            if let title = props.title, !title.isEmpty, (childMap[handle]?.isEmpty ?? true) {
                tepui_button_set_label(ptr, title)
            }
        case .toggle:
            switch props.toggleStyleName {
            case "checkbox":
                tepui_check_button_set_label(ptr, props.title ?? "")
                tepui_check_button_set_active(ptr, (props.isOn ?? false) ? 1 : 0)
            case "button":
                tepui_button_set_label(ptr, props.title ?? "")
                tepui_toggle_button_set_active(ptr, (props.isOn ?? false) ? 1 : 0)
            default:
                ensureToggleRowStructure(for: handle, outerBox: ptr)
                gtk_widget_set_hexpand(ptr, 1)
                if props.frame?.width == nil {
                    tepui_widget_set_align(ptr, 0, -1)
                }
                if let lbl = toggleLabels[handle] {
                    let title = props.title ?? ""
                    tepui_label_set_text(lbl, title)
                    tepui_widget_set_visible(lbl, title.isEmpty ? 0 : 1)
                }
                if let sw = toggleSwitches[handle] {
                    tepui_switch_set_active(sw, (props.isOn ?? false) ? 1 : 0)
                }
            }
        case .textField:
            let current = String(cString: tepui_entry_get_text(ptr))
            let desired = props.text ?? ""
            if current != desired {
                tepui_entry_set_text(ptr, desired)
            }
            tepui_entry_set_placeholder(ptr, props.placeholder)
            styleField(ptr, props.textFieldStyleName)
        case .secureField:
            styleField(ptr, props.textFieldStyleName)
            tepui_password_entry_configure(ptr, props.placeholder)
            let current = String(cString: tepui_entry_get_text(ptr))
            let desired = props.text ?? ""
            if current != desired {
                tepui_entry_set_text(ptr, desired)
            }
        case .textEditor:
            let tv = textEditorViews[handle] ?? tepui_text_editor_get_view(ptr) ?? ptr
            textEditorViews[handle] = tv
            tepui_text_editor_set_frame(ptr, props.textFieldStyleName == "plain" ? 0 : 1)
            let desired = props.text ?? ""
            let current: String = {
                guard let dup = tepui_text_view_dup_text(tv) else { return "" }
                let s = String(cString: dup)
                g_free(dup)
                return s
            }()
            if current != desired {
                tepui_text_view_set_text(tv, desired)
            }
            if let runs = props.textRuns {
                tepui_text_view_clear_styles(tv)
                style(tv, with: runs)
                styledEditors.insert(handle)
            } else if styledEditors.remove(handle) != nil {
                tepui_text_view_clear_styles(tv)
            }
        case .searchBar:
            ensureSearchBarStructure(for: handle, outerBox: ptr)
            if let entry = searchBarEntries[handle] {
                let current = String(cString: tepui_entry_get_text(entry))
                let desired = props.text ?? props.searchText ?? ""
                if current != desired {
                    tepui_entry_set_text(entry, desired)
                }
                let prompt = props.searchPrompt ?? props.placeholder ?? ""
                tepui_search_entry_set_placeholder(entry, prompt)
                // The focus goes only to what can be seen.
                tepui_search_set_minimizes(entry, props.isSearchMinimized == true && props.isFocused != true ? 1 : 0)
            }
        case .navigationStack:
            ensureNavigationStackStructure(for: handle, toolbarView: ptr)
            updateNavigationStackHeader(for: handle)
        case .picker:
            let options = props.options ?? []
            let selected = props.selectedIndex ?? 0
            let style = props.pickerStyleName ?? "menu"
            pickerKinds[handle] = style
            let ctrl = ensurePickerControl(for: handle, root: ptr, props: props)
            if let lbl = pickerLabels[handle] {
                let title = props.title ?? ""
                tepui_label_set_text(lbl, title)
                tepui_widget_set_visible(lbl, title.isEmpty ? 0 : 1)
            }
            if style == "segmented" {
                let rawCtx = callbackContexts[handle].map { Unmanaged.passUnretained($0).toOpaque() }
                if lastDropdownOptions[handle] != options {
                    lastDropdownOptions[handle] = options
                    Self.withCStringArray(options) { ptrs in
                        ptrs.withUnsafeBufferPointer { arrBuf in
                            tepui_toggle_group_configure(
                                ctrl,
                                arrBuf.baseAddress,
                                Int32(arrBuf.count),
                                Int32(selected),
                                { raw, chosen in
                                    guard let raw else { return }
                                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                                    MainActor.assumeIsolated {
                                        box.backend?.handleNativeSelectionChange(box.handle, index: Int(chosen))
                                    }
                                },
                                rawCtx
                            )
                        }
                    }
                } else {
                    tepui_toggle_group_set_active(ctrl, Int32(selected))
                }
            } else if style == "inline" {
                if lastDropdownOptions[handle] != options {
                    lastDropdownOptions[handle] = options
                    let rawCtx = callbackContexts[handle].map { Unmanaged.passUnretained($0).toOpaque() }
                    var buttons: [UnsafeMutablePointer<GtkWidget>?] = []
                    var groupLeader: UnsafeMutablePointer<GtkWidget>?
                    for (idx, opt) in options.enumerated() {
                        let btn: UnsafeMutablePointer<GtkWidget>? = opt.withCString { optPtr in
                            tepui_radio_check_button_new(
                                optPtr,
                                groupLeader,
                                idx == selected ? 1 : 0,
                                { raw, chosen in
                                    guard let raw else { return }
                                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                                    MainActor.assumeIsolated {
                                        box.backend?.handleNativeSelectionChange(box.handle, index: Int(chosen))
                                    }
                                },
                                rawCtx,
                                Int32(idx)
                            )
                        }
                        if groupLeader == nil {
                            groupLeader = btn
                        }
                        buttons.append(btn)
                    }
                    buttons.withUnsafeBufferPointer { buf in
                        tepui_box_clear_and_append(ctrl, buf.baseAddress, Int32(buf.count))
                    }
                } else {
                    tepui_picker_box_set_active_index(ctrl, Int32(selected))
                }
            } else {
                if lastDropdownOptions[handle] != options {
                    lastDropdownOptions[handle] = options
                    Self.withCStringArray(options) { ptrs in
                        ptrs.withUnsafeBufferPointer { arrBuf in
                            tepui_dropdown_set_options(ctrl, arrBuf.baseAddress, Int32(arrBuf.count))
                        }
                    }
                }
                if selected >= 0 {
                    tepui_dropdown_set_selected(ctrl, guint(selected))
                }
            }
        case .datePicker:
            let components = props.options ?? ["date"]
            let showDate = components.contains("date") || components.isEmpty
            let showTime = components.contains("hourAndMinute")
            let ts = props.doubleValue ?? Date().timeIntervalSince1970
            tepui_date_picker_configure(ptr, props.title ?? "", ts, showDate ? 1 : 0, showTime ? 1 : 0)
        case .tableRow:
            tepui_widget_add_css_class(ptr, "tepui-table-row")
            if props.isSelected == true {
                tepui_widget_add_css_class(ptr, "accent")
            } else {
                tepui_widget_remove_css_class(ptr, "accent")
            }
        case .section:
            tepui_preferences_group_configure(ptr, props.title ?? "", props.subtitle ?? "")
            spaceRows(of: handle)
        case .inspector:
            let showSidebar = props.isPresented == true && (childMap[handle]?.count ?? 0) >= 2
            let base = (childMap[handle]?.count ?? 0) > 0 ? nativePointers[childMap[handle]![0]] : nil
            let panel = (childMap[handle]?.count ?? 0) > 1 ? nativePointers[childMap[handle]![1]] : nil
            tepui_inspector_configure(ptr, base, panel, showSidebar ? 1 : 0, inspectorWidth(in: handle))
        case .progress:
            if let value = props.doubleValue {
                let total = props.rangeUpper ?? 1.0
                let fraction = total > 0 ? (value / total) : 0
                tepui_progress_bar_set_fraction(ptr, fraction)
            } else {
                (props.title ?? "").withCString { tepui_progress_box_set_title(ptr, $0) }
            }
        case .gauge:
            let lo = props.rangeLower ?? 0
            let hi = props.rangeUpper ?? 1
            let val = props.doubleValue ?? lo
            tepui_level_bar_configure(ptr, lo, hi, val)
        case .canvas:
            let parentIsZStack = parentMap[handle].flatMap { liveWidgets[$0]?.kind } == .zStack
            let hasExplicitSize = props.frame?.width != nil || props.frame?.height != nil
                || props.frame?.idealWidth != nil || props.frame?.idealHeight != nil
                || props.frame?.minWidth != nil || props.frame?.minHeight != nil
            if parentIsZStack && !hasExplicitSize {
                tepui_drawing_area_set_content_size(ptr, 1, 1)
                tepui_widget_set_expand(ptr, 1, 1)
            } else {
                let contentW = (props.frame?.width ?? props.frame?.idealWidth ?? props.frame?.minWidth)
                    .flatMap { $0.isFinite && $0 > 0 ? Int32($0.rounded()) : nil } ?? 300
                let contentH = (props.frame?.height ?? props.frame?.idealHeight ?? props.frame?.minHeight)
                    .flatMap { $0.isFinite && $0 > 0 ? Int32($0.rounded()) : nil } ?? 200
                tepui_drawing_area_set_content_size(ptr, contentW, contentH)
            }
            if let ctx = callbackContexts[handle] {
                let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
                tepui_drawing_area_set_draw_fn(ptr, { raw, cr, _, _ in
                    guard let raw, let cr else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.renderCairoCanvas(handle: box.handle, cr: cr)
                    }
                }, rawCtx)
                gtk_widget_queue_draw(ptr)
            }
        case .webView:
            if let html = props.webHTML {
                if let base = props.webBaseURL {
                    tepui_webkit_load_html(ptr, html, base)
                } else {
                    tepui_webkit_load_html(ptr, html, nil)
                }
            } else if let url = props.urlString, !url.isEmpty {
                tepui_webkit_load_uri(ptr, url)
            }
        case .videoPlayer:
            tepui_video_set_autoplay(ptr, (props.isOn ?? false) ? 1 : 0)
            if let url = props.urlString, !url.isEmpty {
                tepui_video_set_url(ptr, url)
            } else {
                tepui_video_set_url(ptr, nil)
            }
        case .slider:
            let lower = props.rangeLower ?? 0, upper = max(props.rangeUpper ?? 1, lower + 1e-9)
            let details = props.sliderDetails ?? SliderDetails()
            tepui_slider_configure(
                ptr, lower, upper, props.stepValue ?? 0, details.enabledLower ?? lower, details.enabledUpper ?? upper,
                details.neutralValue == nil ? 0 : 1, details.neutralValue ?? 0,
                props.tintColor.map { GTK4StyleRenderer.cssColor($0, role: .background) } ?? "@accent_bg_color", details.hidesThumb ? 1 : 0
            )
            let oldTicks = sliderTicks.updateValue(details.ticks, forKey: handle)
            if oldTicks ?? [] != details.ticks {
                tepui_slider_clear_ticks(ptr)
                for tick in details.ticks { tepui_slider_add_tick(ptr, tick.value, tick.label) }
            }
            if let val = props.doubleValue {
                tepui_range_set_value(ptr, val)
            }
        case .stepper:
            ensureStepperStructure(for: handle, outerBox: ptr, props: props)
            if let lbl = stepperLabels[handle] {
                let title = props.title ?? ""
                tepui_label_set_text(lbl, title)
                tepui_widget_set_visible(lbl, title.isEmpty ? 0 : 1)
            }
            if let spin = stepperSpins[handle], let val = props.doubleValue {
                tepui_spin_button_set_value(spin, val)
            }
        case .colorPicker:
            ensureColorPickerStructure(for: handle, outerBox: ptr, props: props)
            if let lbl = colorPickerLabels[handle] {
                let title = props.title ?? ""
                tepui_label_set_text(lbl, title)
                tepui_widget_set_visible(lbl, title.isEmpty ? 0 : 1)
            }
            if let btn = colorPickerButtons[handle], let c = props.color {
                syncingColorPickerHandles.insert(handle)
                tepui_color_dialog_button_set_rgba(btn, c.red, c.green, c.blue, c.opacity)
                syncingColorPickerHandles.remove(handle)
            }
        case .disclosureGroup:
            tepui_expander_set_expanded(ptr, (props.isExpanded ?? true) ? 1 : 0)
        case .contentUnavailable:
            let title = props.title ?? ""
            let rawIcon = props.systemImage ?? ""
            let hasCustomChildren = !(childMap[handle] ?? []).isEmpty
            if title.isEmpty && rawIcon.isEmpty && hasCustomChildren {
                tepui_status_page_configure_optional(ptr, "", props.subtitle ?? "", nil)
            } else {
                let icon = rawIcon.isEmpty ? nil : Self.freedesktopIconName(for: rawIcon)
                tepui_status_page_configure_optional(ptr, title, props.subtitle ?? "", icon)
            }
        case .image:
            let typeName = String(cString: tepui_widget_get_type_name(ptr))
            if typeName == "GtkPicture" {
                let fitCode: Int32 = switch props.imageContentMode ?? props.aspectRatioContentMode {
                case "fill": 1
                case "fit": 0
                default: props.isOn == true ? 2 : 3
                }
                tepui_picture_set_content_fit(ptr, fitCode)
                if showResized(props, in: ptr) {
                    // It is made for its size when it draws.
                } else {
                    let (frameW, frameH) = resolvePictureTargetSize(for: handle, props: props)
                    // Its size in points, if its pixels aren't points.
                    func own(_ length: Double?) -> Int32 { length.flatMap { $0 > 0 ? Int32($0.rounded()) : nil } ?? 0 }
                    let hasFrame = frameW > 0 || frameH > 0
                    let targetW = hasFrame ? frameW : own(props.imagePointWidth), targetH = hasFrame ? frameH : own(props.imagePointHeight)
                    if let rawData = props.imageData, !rawData.isEmpty {
                        rawData.withUnsafeBytes { rawBuf in
                            if let base = rawBuf.bindMemory(to: UInt8.self).baseAddress {
                                _ = tepui_picture_set_from_bytes_scaled(ptr, base, gsize(rawBuf.count), targetW, targetH)
                            }
                        }
                    } else if case .filePath(let path) = props.imageSource {
                        _ = tepui_picture_set_from_file_scaled(ptr, path, targetW, targetH)
                    } else if case .named(let name) = props.imageSource {
                        _ = tepui_picture_set_from_file_scaled(ptr, Self.resolveNamedImagePath(name), targetW, targetH)
                    }
                }
                tepui_picture_keep_size(ptr)
            } else if let rawData = props.imageData, !rawData.isEmpty {
                rawData.withUnsafeBytes { rawBuf in
                    if let base = rawBuf.bindMemory(to: UInt8.self).baseAddress {
                        _ = tepui_image_set_from_bytes(ptr, base, gsize(rawBuf.count))
                    }
                }
            } else {
                let icon = Self.freedesktopIconName(for: props.systemImage ?? "")
                tepui_image_set_icon(ptr, icon)
                let size = props.font.flatMap { $0.style == nil && $0.pointSize > 16 ? $0.pointSize : nil }
                if size != nil || props.imageScale != nil {
                    tepui_image_set_pixel_size(ptr, Int32(((size ?? 16) * (props.imageScale ?? 1)).rounded()))
                } else {
                    tepui_image_set_pixel_size(ptr, -1)
                }
            }
        case .scrollView:
            if let axes = props.scrollAxes {
                tepui_scrolled_window_set_axes(
                    ptr,
                    axes.contains(.horizontal) ? 1 : 0,
                    axes.contains(.vertical) ? 1 : 0
                )
            } else {
                tepui_scrolled_window_set_axes(ptr, 0, 1)
            }
            tepui_scrolled_window_hide_bars(ptr, props.scrollIndicatorsHidden == true ? 1 : 0)
            tepui_scrolled_window_snap(ptr, props.scrollSnap == "paging" ? 1 : props.scrollSnap == "aligned" ? 2 : 0,
                Double(props.scrollSnapAnchor?.x ?? 0), Double(props.scrollSnapAnchor?.y ?? 0), props.scrollSnapsByOne == true ? 1 : 0)
            holdScroll(of: ptr, props)
        case .menu:
            let hasCustomLabel = (props.title ?? "").isEmpty && (childMap[handle]?.count ?? 0) >= 2
            if !hasCustomLabel {
                tepui_menu_button_set_label(ptr, props.title ?? "Menu")
            }
            if props.frame?.maxWidth != .infinity {
                gtk_widget_set_hexpand(ptr, 0)
            }
            if props.isCommandMenu == true || props.buttonStyleName == "borderless" || props.buttonStyleName == "plain" {
                tepui_widget_add_css_class(ptr, "flat")
            } else {
                tepui_widget_remove_css_class(ptr, "flat")
            }
            if props.buttonStyleName == "borderedProminent" || props.buttonStyleName == "glassProminent" {
                tepui_widget_add_css_class(ptr, "suggested-action")
            } else {
                tepui_widget_remove_css_class(ptr, "suggested-action")
            }
        case .list:
            tepui_scrolled_window_hide_bars(ptr, props.scrollIndicatorsHidden == true ? 1 : 0)
            holdScroll(of: ptr, props)
            let listPtr = tepui_list_box_unwrap(ptr) ?? ptr
            setCSSClass("tepui-alternating", props.alternatesRows == true, on: ptr)
            let styleName = props.listStyleName
            if styleName == "sidebar" {
                tepui_widget_remove_css_class(listPtr, "boxed-list")
                tepui_widget_add_css_class(listPtr, "navigation-sidebar")
            } else if styleName == "plain" {
                tepui_widget_remove_css_class(listPtr, "boxed-list")
                tepui_widget_remove_css_class(listPtr, "navigation-sidebar")
            } else if tepui_widget_has_css_class_named(listPtr, "navigation-sidebar") == 0 {
                tepui_widget_add_css_class(listPtr, "boxed-list")
                if props.frame?.maxHeight != .infinity {
                    tepui_widget_set_align(listPtr, -1, 1)
                }
            }
            tepui_list_box_set_selection_mode(ptr, listSelectionMode(handle))
            spaceRows(of: handle)
            spaceSections(of: handle)
        case .form:
            if let box = tepui_form_get_box(ptr) { tepui_box_set_spacing(box, Int32(props.listSectionSpacing ?? 18)) }
        case .vStack, .hStack:
            if let spacing = props.spacing {
                tepui_box_set_spacing(ptr, Int32(spacing))
            }
        case .tabView:
            let useTopBar = props.tabViewStyleName == "tabBarOnly" || props.tabViewStyleName == "page"
            tepui_box_set_orientation(ptr, useTopBar ? 0 : 1)
            let switcher: UnsafeMutablePointer<GtkWidget>
            if let existingSwitcher = tabSwitcherBoxes[handle], tabContentBoxes[handle] != nil {
                switcher = existingSwitcher
            } else {
                guard let newSwitcher = gtk_box_new(useTopBar ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, 0),
                      let newContent = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) else {
                    break
                }
                gtk_widget_set_hexpand(newContent, 1)
                gtk_widget_set_vexpand(newContent, 1)
                let pair: [UnsafeMutablePointer<GtkWidget>?] = [newSwitcher, newContent]
                pair.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(ptr, buf.baseAddress, Int32(buf.count))
                }
                tabSwitcherBoxes[handle] = newSwitcher
                tabContentBoxes[handle] = newContent
                switcher = newSwitcher
            }
            tepui_box_set_orientation(switcher, useTopBar ? 1 : 0)
            let options = props.options ?? []
            let rawIcons = props.tabIcons ?? []
            let resolvedIcons = options.indices.map { idx -> String in
                let raw = idx < rawIcons.count ? rawIcons[idx] : ""
                return raw.isEmpty ? "" : Self.freedesktopIconName(for: raw)
            }
            let rawBadges = props.tabBadges ?? []
            let paddedBadges = options.indices.map { idx -> String in
                idx < rawBadges.count ? rawBadges[idx] : ""
            }
            let selectedIndex = props.selectedIndex ?? 0
            let rawCtx = callbackContexts[handle].map { Unmanaged.passUnretained($0).toOpaque() }
            let onSelect: tepui_int_fn = { raw, tabIdx in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeSelectionChange(box.handle, index: Int(tabIdx))
                }
            }
            Self.withCStringArray(options) { titlePtrs in
                Self.withCStringArray(resolvedIcons) { iconPtrs in
                    Self.withCStringArray(paddedBadges) { badgePtrs in
                        titlePtrs.withUnsafeBufferPointer { tBuf in
                            iconPtrs.withUnsafeBufferPointer { iBuf in
                                badgePtrs.withUnsafeBufferPointer { bBuf in
                                    if useTopBar {
                                        tepui_tab_bar_configure_top(
                                            switcher,
                                            tBuf.baseAddress,
                                            iBuf.baseAddress,
                                            bBuf.baseAddress,
                                            Int32(options.count),
                                            Int32(selectedIndex),
                                            onSelect,
                                            rawCtx
                                        )
                                    } else {
                                        tepui_tab_bar_configure_sidebar(
                                            switcher,
                                            tBuf.baseAddress,
                                            iBuf.baseAddress,
                                            bBuf.baseAddress,
                                            Int32(options.count),
                                            Int32(selectedIndex),
                                            onSelect,
                                            rawCtx
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            placeTabParts(of: handle, children: childMap[handle] ?? [])
        default:
            break
        }

        if props.isDisabled == true, gtk_widget_get_sensitive(ptr) != 0,
           tepui_widget_has_focus_within(searchBarEntries[handle] ?? ptr) != 0 {
            // First, or GTK's controller doesn't notice and says nothing when the focus comes again.
            tepui_drop_focus_within(ptr)
            // Nothing is passed on while an update is applied.
            Task { @MainActor [weak self] in self?.focusHandlers[handle]?(false) }
        }
        gtk_widget_set_sensitive(ptr, (props.isDisabled ?? false) ? 0 : 1)
        // Only when the app changes it: until then the user may move the focus.
        switch descriptor.kind {
        case .text, .image, .vStack, .hStack, .zStack, .shape, .color, .group, .grid:
            tepui_widget_set_focusable_view(ptr, props.isFocused != nil && props.isDisabled != true ? 1 : 0)
        default: break
        }
        if props.isFocused != appliedFocus[handle] {
            appliedFocus[handle] = props.isFocused
            if let isFocused = props.isFocused { tepui_widget_set_focused(searchBarEntries[handle] ?? ptr, isFocused ? 1 : 0) }
        }
        // After the focus: an entry that gets it selects all its text.
        if let offsets = props.textSelection?.offsets { applyTextSelection(offsets, to: handle) }
        gtk_widget_set_opacity(ptr, props.opacity ?? 1)
        if let help = props.helpText, !help.isEmpty {
            gtk_widget_set_tooltip_text(ptr, help)
        } else if props.helpText != nil {
            gtk_widget_set_tooltip_text(ptr, nil)
        }
        if let flashes = props.scrollBarFlashes, flashes != shownBarFlashes.updateValue(flashes, forKey: handle) {
            tepui_scrolled_window_flash_bars(ptr)
        }
        if props.pointerStyle != appliedPointers[handle] {
            appliedPointers[handle] = props.pointerStyle
            gtk_widget_set_cursor_from_name(ptr, props.pointerStyle.flatMap { Self.cursorNames[$0] })
        }
        setCSSClass("tepui-no-focus-effect", props.hidesFocusEffect == true, on: ptr)
        if let padding = props.padding, props.paddingInsideBackground != true && props.paddingInsideFrame != true {
            tepui_apply_margins(
                ptr,
                Int32(padding.top),
                Int32(padding.bottom),
                Int32(padding.leading),
                Int32(padding.trailing)
            )
        }
        if let frame = props.frame {
            var finiteW = (frame.width ?? frame.minWidth).flatMap { $0.isFinite ? Int32($0.rounded()) : nil } ?? -1
            var finiteH = (frame.height ?? frame.minHeight).flatMap { $0.isFinite ? Int32($0.rounded()) : nil } ?? -1
            if let ratio = props.aspectRatio, ratio > 0 {
                if finiteW > 0 && finiteH <= 0 {
                    finiteH = max(1, Int32((Double(finiteW) / ratio).rounded()))
                } else if finiteH > 0 && finiteW <= 0 {
                    finiteW = max(1, Int32((Double(finiteH) * ratio).rounded()))
                }
            }
            if finiteW > 0 || finiteH > 0 {
                tepui_widget_set_size_request(ptr, finiteW, finiteH)
            }
            if descriptor.kind == .group, props.gestureKind == nil, props.windowTabs == nil {
                let width = frame.width.map { $0.isFinite ? Int32($0.rounded()) : 0 } ?? 0
                let height = frame.height.map { $0.isFinite ? Int32($0.rounded()) : 0 } ?? 0
                tepui_fixed_frame_set(ptr, max(width, 0), max(height, 0))
                // Else GTK has it expand as what is in it does.
                if width > 0 { gtk_widget_set_hexpand(ptr, 0) }
                if height > 0 { gtk_widget_set_vexpand(ptr, 0) }
            }
            let maxWidth = limit(of: handle, .horizontal), maxHeight = limit(of: handle, .vertical)
            tepui_widget_set_limits(ptr, maxWidth, maxHeight)
            let expandH = frame.maxWidth == .infinity && props.fixedSizeHorizontal != true
            let expandV = frame.maxHeight == .infinity && props.fixedSizeVertical != true
            let isGeometryClamp = descriptor.kind == .group && props.gestureKind == "geometry"
            let isLayoutSlot = isGeometryClamp && isCustomLayoutSlot(handle)
            let isTransparentWrapper = (descriptor.kind == .group && !isLayoutSlot)
                || descriptor.kind == .sheet || descriptor.kind == .popover
                || descriptor.kind == .alert || descriptor.kind == .confirmationDialog
                || descriptor.kind == .contextMenu
            let clampFillsH = isGeometryClamp && !isLayoutSlot && finiteW <= 0 && frame.maxWidth != nil && props.fixedSizeHorizontal != true
            let inheritH = clampFillsH || (finiteW <= 0 && props.fixedSizeHorizontal != true && isTransparentWrapper && expandsHorizontally(handle))
            let inheritV = finiteH <= 0 && props.fixedSizeVertical != true && (isTransparentWrapper || descriptor.kind == .vStack) && expandsVertically(handle)
            if isGeometryClamp {
                let clampW: Int32 = if let w = frame.width, w.isFinite, w > 0 {
                    Int32(w.rounded())
                } else if let mw = frame.maxWidth, mw.isFinite, mw > 0 {
                    Int32(mw.rounded())
                } else {
                    0
                }
                tepui_geometry_clamp_set_max_width(ptr, clampW)
                if let innerBox = tepui_geometry_clamp_get_box(ptr) {
                    gtk_widget_set_vexpand(innerBox, (expandV || inheritV) ? 1 : 0)
                    tepui_clip_box_set_ignores_child_min(innerBox, props.ignoresChildMinSize == true ? 1 : 0)
                }
            }
            if expandH || inheritH {
                gtk_widget_set_hexpand(ptr, 1)
            }
            if expandV || inheritV {
                gtk_widget_set_vexpand(ptr, 1)
            }
            if (frame.width != nil || maxWidth > 0) && !expandH {
                gtk_widget_set_hexpand(ptr, 0)
            }
            if (frame.height != nil || maxHeight > 0) && !expandV {
                gtk_widget_set_vexpand(ptr, 0)
            }
            let align = frame.alignment
            if descriptor.kind == .text && props.textAlignment == nil && (finiteW > 0 || finiteH > 0 || expandH || maxWidth > 0) {
                let labelCode: Int32 = switch align.horizontal.kind {
                case .leading, .listRowSeparatorLeading: 0
                case .center: 1
                case .trailing, .listRowSeparatorTrailing: 2
                }
                tepui_label_set_alignment(ptr, labelCode)
            }
            if descriptor.kind == .text {
                let down: Float = switch align.vertical.kind {
                case .top, .firstTextBaseline: 0
                case .center: 0.5
                case .bottom, .lastTextBaseline: 1
                }
                tepui_label_set_yalign(ptr, down)
            }
            // Expanded axes (and naturally horizontally-filling controls when only height is constrained)
            // must use GTK_ALIGN_FILL (0) so the widget stretches across the free space.
            let place = stackPlaces[handle]
            let hCode: Int32 = if expandH || inheritH || (finiteW <= 0 && shouldFillHorizontallyInVStack(handle)) {
                0
            } else if let place, place.horizontal >= 0 {
                place.horizontal
            } else if maxWidth > 0 {
                2
            } else {
                switch align.horizontal.kind {
                case .leading, .listRowSeparatorLeading: 1
                case .center: 2
                case .trailing, .listRowSeparatorTrailing: 3
                }
            }
            let vCode: Int32 = if expandV || inheritV || (finiteH <= 0 && maxHeight <= 0 && (descriptor.kind == .scrollView || descriptor.kind == .list || descriptor.kind == .table || descriptor.kind == .textEditor || fillsItsRoom(descriptor.kind))) {
                0
            } else if let place, place.vertical >= 0 {
                place.vertical
            } else if isDirectChildOfVerticalScroll(handle) {
                1
            } else if maxHeight > 0 {
                2
            } else {
                switch align.vertical.kind {
                case .top, .firstTextBaseline: 1
                case .center: 2
                case .bottom, .lastTextBaseline: 3
                }
            }
            tepui_widget_set_align(ptr, hCode, vCode)
        }
        if descriptor.kind != .text,
           let frame = props.frame,
           (frame.width?.isFinite == true && (frame.width ?? 0) > 0)
            || (frame.maxWidth?.isFinite == true && (frame.maxWidth ?? 0) > 0) {
            refreshConstrainedTextFit(in: handle)
        }
        if props.fixedSizeHorizontal == true {
            gtk_widget_set_hexpand(ptr, 0)
        }
        if props.fixedSizeVertical == true {
            gtk_widget_set_vexpand(ptr, 0)
        }
        if placedInHeight.contains(handle) { gtk_widget_set_vexpand(ptr, 1) }
        syncFixedRatio(of: handle, ptr: ptr)
        if let priority = props.layoutPriority, priority > 0 {
            if props.fixedSizeHorizontal != true {
                gtk_widget_set_hexpand(ptr, 1)
            }
        }
        if props.ignoresSafeArea == true {
            gtk_widget_set_margin_top(ptr, 0)
            gtk_widget_set_margin_bottom(ptr, 0)
            gtk_widget_set_margin_start(ptr, 0)
            gtk_widget_set_margin_end(ptr, 0)
            gtk_widget_set_hexpand(ptr, 1)
            gtk_widget_set_vexpand(ptr, 1)
        }

        // Accessibility (a11y.*): GtkAccessible properties, identifier, and recursive hidden state.
        if let label = props.accessibilityLabel, !label.isEmpty {
            tepui_accessible_set_label(ptr, label)
        }
        if let hint = props.accessibilityHint, !hint.isEmpty {
            tepui_accessible_set_description(ptr, hint)
        }
        if let value = props.accessibilityValue {
            tepui_accessible_set_value_text(ptr, value)
        }
        if let ident = props.accessibilityIdentifier, !ident.isEmpty {
            tepui_widget_set_name_str(ptr, ident)
        }
        let hidden = (props.accessibilityHidden == true) || isAccessibilityHidden(handle)
        colorRows([handle])
        if let isLayout = props.isScrollTargetLayout { tepui_widget_set_snap_layout(ptr, isLayout ? 1 : 0) }
        if props.interactiveDismissDisabled != nil || props.sheetBackground != nil || props.sheetCornerRadius != nil, let sheet = presentingSheet(of: handle) { syncSheetClosing(for: sheet) }
        if props.layoutDirection != nil || directedWidgets.contains(handle) {
            tepui_widget_set_direction(ptr, props.layoutDirection == nil ? 0 : props.layoutDirection == .leftToRight ? 1 : 2)
            if props.layoutDirection == nil { directedWidgets.remove(handle) } else { directedWidgets.insert(handle) }
        }
        if let traits = props.accessibilityTraits {
            if traits.contains(.isHeader) { tepui_accessible_set_level(ptr, Int32(props.headingLevel ?? 0)) }
            tepui_accessible_set_role(
                ptr, traits.contains(.isHeader) ? 1 : 0, traits.contains(.isButton) ? 1 : 0, traits.contains(.isImage) ? 1 : 0
            )
            tepui_accessible_set_selected(ptr, traits.contains(.isSelected) ? 1 : 0)
        }
        if props.hidesSeparatorAbove != nil || props.hidesSeparatorBelow != nil, let list = parentMap[handle],
           liveWidgets[list]?.kind == .list {
            syncRowSeparators(in: list)
        }
        if hidden || props.accessibilityHidden != nil || props.readsOnlyItsLabel {
            applyAccessibilityHiddenRecursively(handle: handle, hidden: hidden)
        }

        // Keyboard shortcuts (.keyboardShortcut) & Drag-and-Drop (.draggable / .dropDestination).
        syncKeyboardShortcut(for: handle, ptr: ptr, shortcut: props.keyboardShortcut)
        if let dragPayload = props.dragPayload, !dragPayload.isEmpty {
            tepui_attach_drag_source(ptr, dragPayload, { payload, x, y in
                let payload = payload.map { String(cString: $0) } ?? ""
                return tepui_copy_text(MainActor.assumeIsolated { _DragCenter.began(payload, at: CGPoint(x: x, y: y)) })
            }, { scale, width, height in
                guard let picture = MainActor.assumeIsolated({ _DragCenter.picture(scale: scale) }) else { return nil }
                width?.pointee = Int32(picture.width)
                height?.pointee = Int32(picture.height)
                guard let pixels = malloc(picture.rgba.count) else { return nil }
                picture.rgba.copyBytes(to: pixels.assumingMemoryBound(to: UInt8.self), count: picture.rgba.count)
                return pixels.assumingMemoryBound(to: UInt8.self)
            }, { accepted in
                MainActor.assumeIsolated { _DragCenter.ended(accepted: accepted != 0) }
            })
        } else {
            tepui_detach_drag_source(ptr)
        }
        if props.acceptsDrop == true || dropHandlers[handle] != nil {
            syncDropTarget(for: handle, ptr: ptr)
        }
        tepui_row_sync_movable(ptr, props.movableRow == nil ? 0 : 1, props.rowDrop == nil ? 0 : 1)

        if props.windowTabs != nil { syncWindowTabs(of: handle, ptr: ptr) }

        var effectiveProps = props
        if descriptor.kind == .group, props.gestureKind == "geometry", let box = tepui_geometry_clamp_get_box(ptr) {
            if let outline = props.clipPath, let cr = tepui_path_context_new() {
                traceCairoPath(outline, cr: cr)
                tepui_clip_box_take_path(box, cr)
                effectiveProps.cornerRadius = nil
            } else {
                tepui_clip_box_take_path(box, nil)
            }
        }
        // The frames of a transition come from the core.
        if effectiveProps.animationName == nil, effectiveProps.transitionName == nil, let batchAnim = activeBatchAnimationName {
            effectiveProps.animationName = batchAnim
        }
        if let slotHandle = customLayoutSlotAncestor(for: handle),
           effectiveProps.offsetX != nil || effectiveProps.offsetY != nil {
            effectiveProps.offsetX = nil
            effectiveProps.offsetY = nil
            syncCustomLayoutSlotPosition(slotHandle: slotHandle, refreshChildCSS: false)
        }

        if isCustomLayoutSlot(handle), let (_, x, y) = firstPlacedOffsetDescendant(under: handle), x < 0 || y < 0 {
            // Margins, which place the slot, cannot be negative.
            effectiveProps.offsetX = min(0, x.rounded())
            effectiveProps.offsetY = min(0, y.rounded())
        }
        if let x = effectiveProps.shiftX, let y = effectiveProps.shiftY, x != 0 || y != 0 {
            let size = liveSize(of: handle)
            if size == .zero, isLiveDisplayActive {
                // It isn't laid out yet, and would show in its place for a frame.
                effectiveProps.opacity = 0
            } else {
                effectiveProps.offsetX = (effectiveProps.offsetX ?? 0) + x * size.width
                effectiveProps.offsetY = (effectiveProps.offsetY ?? 0) + y * size.height
            }
        }

        // Sync native libadwaita typography & semantic CSS classes cleanly (removing stale classes on update).
        let targetAdwaitaClasses = Set(GTK4StyleRenderer.adwaitaCSSClasses(for: effectiveProps, kind: descriptor.kind))
        let previousAdwaitaClasses = appliedAdwaitaClasses[handle] ?? []
        for stale in previousAdwaitaClasses.subtracting(targetAdwaitaClasses) {
            tepui_widget_remove_css_class(ptr, stale)
        }
        for cls in targetAdwaitaClasses.subtracting(previousAdwaitaClasses) {
            tepui_widget_add_css_class(ptr, cls)
        }
        if targetAdwaitaClasses.isEmpty {
            appliedAdwaitaClasses.removeValue(forKey: handle)
        } else {
            appliedAdwaitaClasses[handle] = targetAdwaitaClasses
        }

        let cssClass = GTK4StyleRenderer.cssClass(for: handle, inWindow: windowNumber)
        let cssRules = GTK4StyleRenderer.cssRules(
            for: effectiveProps,
            handle: handle,
            inWindow: windowNumber,
            kind: descriptor.kind,
            textZoomScale: textZoomScale
        )
        updateWidgetSharedCSS(ptr: ptr, handle: handle, cssClass: cssClass, cssRules: cssRules)
        let shouldClipOverflow = (
            (effectiveProps.cornerRadius ?? 0) > 0 || ["circle", "capsule", "ellipse"].contains(props.shapeKind)
        ) && descriptor.kind != .text && descriptor.kind != .button
        // An image larger than its frame is drawn over it, but not over the views beside one that the window has no room for.
        let cutsImage = descriptor.kind == .image && props.isOn != true && props.frame == nil
        tepui_widget_set_overflow_hidden(ptr, shouldClipOverflow || cutsImage || props.isClipped == true ? 1 : 0)
        gtk_widget_set_can_target(ptr, props.allowsHitTesting == false ? 0 : 1)
        tepui_stack_set_solid(ptr, props.backgroundColor != nil ? 1 : 0)
        if [.scrollView, .list, .form, .table].contains(descriptor.kind) { tepui_set_scroll_disabled(ptr, props.scrollDisabled == true ? 1 : 0) }
    }

    private func updateWidgetSharedCSS(
        ptr: UnsafeMutablePointer<GtkWidget>,
        handle: WidgetHandle,
        cssClass: String,
        cssRules: String
    ) {
        if cssRules.isEmpty {
            tepui_widget_remove_css_class(ptr, cssClass)
            if widgetCSSRules.removeValue(forKey: handle) != nil {
                markSharedCSSDirty()
            }
        } else {
            tepui_widget_add_css_class(ptr, cssClass)
            if widgetCSSRules[handle] != cssRules {
                widgetCSSRules[handle] = cssRules
                markSharedCSSDirty()
            }
        }
    }

    private func markSharedCSSDirty() {
        sharedCSSDirty = true
        if !isInFlushBatch {
            flushSharedCSSProvider()
        }
    }

    private func customLayoutSlotAncestor(for handle: WidgetHandle) -> WidgetHandle? {
        var cur = parentMap[handle]
        var steps = 0
        while let candidate = cur, steps < 4 {
            if let desc = liveWidgets[candidate],
               desc.kind == .group,
               desc.properties.gestureKind == "geometry",
               let grandParent = parentMap[candidate],
               let gpDesc = liveWidgets[grandParent],
               gpDesc.kind == .zStack,
               gpDesc.properties.gestureKind == "geometry" {
                return candidate
            }
            cur = parentMap[candidate]
            steps += 1
        }
        return nil
    }

    private func firstPlacedOffsetDescendant(
        under handle: WidgetHandle,
        depth: Int = 0
    ) -> (WidgetHandle, Double, Double)? {
        guard depth < 4 else { return nil }
        for child in childMap[handle] ?? [] {
            if let props = liveWidgets[child]?.properties,
               props.offsetX != nil || props.offsetY != nil {
                return (child, props.offsetX ?? 0, props.offsetY ?? 0)
            }
            if let nested = firstPlacedOffsetDescendant(under: child, depth: depth + 1) {
                return nested
            }
        }
        return nil
    }

    private func syncCustomLayoutSlotPosition(slotHandle: WidgetHandle, refreshChildCSS: Bool) {
        guard let slotPtr = nativePointers[slotHandle],
              let parentHandle = parentMap[slotHandle],
              let parentDesc = liveWidgets[parentHandle],
              parentDesc.kind == .zStack,
              parentDesc.properties.gestureKind == "geometry" else {
            return
        }
        if let (placedHandle, ox, oy) = firstPlacedOffsetDescendant(under: slotHandle) {
            tepui_widget_set_layout_position(slotPtr, Int32(ox.rounded()), Int32(oy.rounded()))
            let isOutside = ox < 0 || oy < 0
            if isOutside || slotsOutsideLayout.contains(slotHandle), let slotDesc = liveWidgets[slotHandle] {
                if isOutside { slotsOutsideLayout.insert(slotHandle) } else { slotsOutsideLayout.remove(slotHandle) }
                applyNativeProperties(slotDesc, handle: slotHandle, to: slotPtr)
            }
            if refreshChildCSS,
               let placedDesc = liveWidgets[placedHandle],
               let placedPtr = nativePointers[placedHandle] {
                applyNativeProperties(placedDesc, handle: placedHandle, to: placedPtr)
            }
        } else {
            tepui_widget_set_layout_position(slotPtr, 0, 0)
        }
    }

    private func applySidebarListStyleIfUnstyled(under root: WidgetHandle) {
        if let desc = liveWidgets[root], desc.kind == .list {
            if desc.properties.listStyleName == nil, let ptr = nativePointers[root] {
                let listPtr = tepui_list_box_unwrap(ptr) ?? ptr
                tepui_widget_remove_css_class(listPtr, "boxed-list")
                tepui_widget_add_css_class(listPtr, "navigation-sidebar")
                tepui_widget_set_align(listPtr, -1, 0)
            }
            return
        }
        for child in childMap[root] ?? [] {
            if liveWidgets[child]?.kind == .navigationSplitView { continue }
            applySidebarListStyleIfUnstyled(under: child)
        }
    }

    private func ensurePickerControl(
        for handle: WidgetHandle,
        root: UnsafeMutablePointer<GtkWidget>,
        props: WidgetProperties
    ) -> UnsafeMutablePointer<GtkWidget> {
        if let existing = pickerControls[handle] {
            return existing
        }
        let typeName = String(cString: tepui_widget_get_type_name(root))
        let style = props.pickerStyleName ?? "menu"
        let hasTitle = !(props.title ?? "").isEmpty
        if hasTitle && typeName == "GtkBox" {
            let lbl = gtk_label_new(props.title ?? "")
            if let lbl {
                tepui_label_set_alignment(lbl, 0)
                if style != "inline" {
                    gtk_widget_set_hexpand(lbl, 1)
                }
                pickerLabels[handle] = lbl
            }
            let ctrl: UnsafeMutablePointer<GtkWidget>?
            if style == "segmented" {
                ctrl = tepui_toggle_group_new()
            } else if style == "inline" {
                ctrl = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4)
            } else {
                ctrl = tepui_dropdown_new()
            }
            if let ctrl {
                let parts: [UnsafeMutablePointer<GtkWidget>?] = [lbl, ctrl]
                parts.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(root, buf.baseAddress, Int32(buf.count))
                }
                // Keep inner label expansion scoped to this picker row so an enclosing HStack
                // does not treat the picker as a greedy spacer (which starves sibling wrapping
                // GtkLabels and triggers GTK 4.14 height-for-width criticals). Explicit
                // `.frame(maxWidth: .infinity)` still enables hexpand in applyNativeProperties.
                gtk_widget_set_hexpand(root, 0)
                pickerControls[handle] = ctrl
                return ctrl
            }
        }
        pickerControls[handle] = root
        return root
    }

    private func flushSharedCSSProvider() {
        sharedCSSDirty = false
        guard let provider = sharedCSSProvider else { return }
        let isDark = tepui_is_dark_mode() != 0
        var baseCSS = Self.effectiveBaseCSS(isDark: isDark)
        let zoomCSS = Self.textZoomCSS(scale: textZoomScale)
        if !zoomCSS.isEmpty {
            baseCSS += "\n" + zoomCSS
        }
        if widgetCSSRules.isEmpty {
            baseCSS.withCString { tepui_shared_css_provider_update(provider, $0) }
            return
        }
        let dynamicRules = widgetCSSRules
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map(\.value)
            .joined(separator: "\n")
        let combined = baseCSS + "\n" + dynamicRules
        combined.withCString { tepui_shared_css_provider_update(provider, $0) }
    }

    private static func resolveNamedImagePath(_ name: String) -> String {
        TepAssetCatalog.resolveImagePath(named: name) ?? name
    }

    private static func withCStringArray(
        _ strings: [String],
        index: Int = 0,
        accumulated: [UnsafePointer<CChar>?] = [],
        body: ([UnsafePointer<CChar>?]) -> Void
    ) {
        if index >= strings.count {
            body(accumulated)
            return
        }
        strings[index].withCString { cStr in
            var next = accumulated
            next.append(cStr)
            withCStringArray(strings, index: index + 1, accumulated: next, body: body)
        }
    }

    private func applyForegroundPaint(_ props: WidgetProperties, to widget: UnsafeMutablePointer<GtkWidget>) {
        // The gradient would hide the colors that parts of a text have of their own.
        let hasColors = props.textRuns?.contains { $0.foregroundColor != nil || $0.link != nil || $0.image != nil } == true
        guard let painted = props.foregroundPaint, !hasColors else {
            tepui_widget_set_foreground_paint(widget, 0, 0, 0, 0, 0, 0, 0, 0, nil, nil, nil, nil, nil, 0)
            return
        }
        let paint = painted.paint, colors = paint.stops.map { resolvedCanvasRGBA($0.color, widget: widget) }
        tepui_widget_set_foreground_paint(
            widget, paint.kind == .linear ? 1 : paint.kind == .radial ? 2 : 3,
            paint.start.x, paint.start.y, paint.end.x, paint.end.y, paint.radius, painted.isElliptical ? 1 : 0, paint.angle,
            paint.stops.map(\.location), colors.map(\.0), colors.map(\.1), colors.map(\.2), colors.map(\.3), Int32(colors.count)
        )
    }

    func resolvedCanvasRGBA(_ color: ColorValue, widget: UnsafeMutablePointer<GtkWidget>?) -> (Double, Double, Double, Double) {
        let isDark = tepui_is_dark_mode() != 0
        switch color.semantic {
        case .primary:
            var r = 0.0, g = 0.0, b = 0.0, a = 1.0
            tepui_widget_get_fg_rgba(widget, &r, &g, &b, &a)
            return (r, g, b, a * color.opacity)
        case .secondary:
            var r = 0.0, g = 0.0, b = 0.0, a = 1.0
            tepui_widget_get_fg_rgba(widget, &r, &g, &b, &a)
            return (r, g, b, a * min(color.opacity, 0.6))
        case .tertiary:
            var r = 0.0, g = 0.0, b = 0.0, a = 1.0
            tepui_widget_get_fg_rgba(widget, &r, &g, &b, &a)
            return (r, g, b, a * min(color.opacity, 0.38))
        case .accent:
            return isDark ? (0.471, 0.682, 0.929, color.opacity) : (0.208, 0.518, 0.894, color.opacity)
        case .separator:
            var r = 0.0, g = 0.0, b = 0.0, a = 1.0
            tepui_widget_get_fg_rgba(widget, &r, &g, &b, &a)
            return (r, g, b, a * 0.18)
        case .background:
            return isDark ? (0.141, 0.141, 0.141, color.opacity) : (0.980, 0.980, 0.980, color.opacity)
        case .secondaryBackground:
            return isDark ? (0.118, 0.118, 0.118, color.opacity) : (1.0, 1.0, 1.0, color.opacity)
        case .tertiaryBackground:
            return isDark ? (0.188, 0.188, 0.188, color.opacity) : (1.0, 1.0, 1.0, color.opacity)
        default:
            return (color.red, color.green, color.blue, color.opacity)
        }
    }

    private func renderCairoCanvas(handle: WidgetHandle, cr: OpaquePointer) {
        guard let commands = liveWidgets[handle]?.properties.canvasCommands else { return }
        let widgetPtr = nativePointers[handle]
        let scale = widgetPtr.map { Double(gtk_widget_get_scale_factor($0)) } ?? 1
        var cr = cr, layers: [(below: OpaquePointer, layer: CanvasLayer)] = []
        defer { while let (below, layer) = layers.popLast() { finish(layer, cr, on: below, widget: widgetPtr); cr = below } }
        for command in commands {
            switch command {
            case .layer(let layer):
                guard let inner = tepui_cairo_layer_begin(cr, scale, layer.margin) else { continue }
                layers.append((cr, layer))
                cr = inner
            case .endLayer:
                guard let (below, layer) = layers.popLast() else { continue }
                finish(layer, cr, on: below, widget: widgetPtr)
                cr = below
            case .clipPath(let elements, let eoFill, let isInverse):
                traceCairoPath(elements, cr: cr)
                tepui_cairo_clip_path(cr, eoFill ? 1 : 0, isInverse ? 1 : 0)
            case .clip(let rect):
                tepui_cairo_clip_rect(cr, rect.origin.x, rect.origin.y, rect.size.width, rect.size.height)
            case .fill(let elements, let color):
                traceCairoPath(elements, cr: cr)
                let (r, g, b, a) = resolvedCanvasRGBA(color, widget: widgetPtr)
                tepui_cairo_set_rgba(cr, r, g, b, a)
                tepui_cairo_fill(cr)
            case .stroke(let elements, let color, let lineWidth, let dash, let ends):
                traceCairoPath(elements, cr: cr)
                let (r, g, b, a) = resolvedCanvasRGBA(color, widget: widgetPtr)
                tepui_cairo_set_rgba(cr, r, g, b, a)
                strokeCairoPath(CanvasStroke(lineWidth: lineWidth, dash: dash, ends: ends), cr: cr)
            case .paint(let elements, let paint, let stroke, let eoFill):
                traceCairoPath(elements, cr: cr)
                let colors = paint.stops.map { resolvedCanvasRGBA($0.color, widget: widgetPtr) }
                if paint.kind == .color, case let (r, g, b, a)? = colors.first {
                    tepui_cairo_set_rgba(cr, r, g, b, a)
                } else {
                    let kind: Int32 = paint.kind == .linear ? 1 : paint.kind == .radial ? 2 : 3
                    tepui_cairo_set_gradient(
                        cr, kind, paint.start.x, paint.start.y, paint.end.x, paint.end.y, paint.radius, paint.yScale, paint.angle,
                        paint.stops.map(\.location), colors.map(\.0), colors.map(\.1), colors.map(\.2), colors.map(\.3), Int32(colors.count)
                    )
                }
                if let stroke {
                    strokeCairoPath(stroke, cr: cr)
                } else {
                    tepui_cairo_set_even_odd(cr, eoFill == true ? 1 : 0)
                    tepui_cairo_fill(cr)
                    tepui_cairo_set_even_odd(cr, 0)
                }
            case .mesh(let mesh):
                let colors = mesh.colors.map { resolvedCanvasRGBA($0, widget: widgetPtr) }
                let mixes = (0..<max(mesh.cornersInRow, mesh.cornersInColumn)).map(mesh.mix)
                tepui_cairo_paint_mesh(
                    cr, Int32(mesh.columns), Int32(mesh.rows), Int32(mesh.cornersInRow), Int32(mesh.cornersInColumn), mesh.corners,
                    mixes.map { Int32($0.from) }, mixes.map(\.part), colors.flatMap { [$0.0, $0.1, $0.2, $0.3] }
                )
            case .drawText(let text, let pt, let color, let fontSize, let anchor, let isBold):
                let label = CanvasText(runs: [.init(text: text, size: fontSize, weight: isBold == true ? 600 : 400, color: color)])
                draw(label, at: pt, anchor: anchor ?? LayoutPoint(x: 0, y: 0), cr: cr, widget: widgetPtr)
            case .styledText(let text, let pt, let anchor):
                draw(text, at: pt, anchor: anchor, cr: cr, widget: widgetPtr)
            case .save:
                tepui_cairo_save_state(cr)
            case .restore:
                tepui_cairo_restore_state(cr)
            case .translate(let x, let y):
                tepui_cairo_translate_xy(cr, x, y)
            case .rotate(let radians):
                tepui_cairo_rotate_rad(cr, radians)
            case .scale(let x, let y):
                tepui_cairo_scale_xy(cr, x, y)
            case .drawImage(let name, let pt, let size, let anchor):
                let resolved = Self.resolveNamedImagePath(name)
                tepui_cairo_draw_image_file(
                    cr,
                    resolved,
                    pt.x,
                    pt.y,
                    size?.width ?? 0,
                    size?.height ?? 0,
                    anchor?.x ?? 0,
                    anchor?.y ?? 0
                )
            case .fillLinearGradient(let elements, let stops, let start, let end):
                traceCairoPath(elements, cr: cr)
                let offsets = stops.map(\.location)
                let resolvedStops = stops.map { resolvedCanvasRGBA($0.color, widget: widgetPtr) }
                let rs = resolvedStops.map(\.0)
                let gs = resolvedStops.map(\.1)
                let bs = resolvedStops.map(\.2)
                let alphas = resolvedStops.map(\.3)
                offsets.withUnsafeBufferPointer { oBuf in
                    rs.withUnsafeBufferPointer { rBuf in
                        gs.withUnsafeBufferPointer { gBuf in
                            bs.withUnsafeBufferPointer { bBuf in
                                alphas.withUnsafeBufferPointer { aBuf in
                                    tepui_cairo_fill_linear_grad(
                                        cr, start.x, start.y, end.x, end.y,
                                        oBuf.baseAddress, rBuf.baseAddress, gBuf.baseAddress, bBuf.baseAddress, aBuf.baseAddress,
                                        Int32(stops.count)
                                    )
                                }
                            }
                        }
                    }
                }
            case .fillRadialGradient(let elements, let stops, let center, let sr, let er):
                traceCairoPath(elements, cr: cr)
                let offsets = stops.map(\.location)
                let resolvedStops = stops.map { resolvedCanvasRGBA($0.color, widget: widgetPtr) }
                let rs = resolvedStops.map(\.0)
                let gs = resolvedStops.map(\.1)
                let bs = resolvedStops.map(\.2)
                let alphas = resolvedStops.map(\.3)
                offsets.withUnsafeBufferPointer { oBuf in
                    rs.withUnsafeBufferPointer { rBuf in
                        gs.withUnsafeBufferPointer { gBuf in
                            bs.withUnsafeBufferPointer { bBuf in
                                alphas.withUnsafeBufferPointer { aBuf in
                                    tepui_cairo_fill_radial_grad(
                                        cr, center.x, center.y, sr, er,
                                        oBuf.baseAddress, rBuf.baseAddress, gBuf.baseAddress, bBuf.baseAddress, aBuf.baseAddress,
                                        Int32(stops.count)
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func finish(_ layer: CanvasLayer, _ picture: OpaquePointer, on below: OpaquePointer, widget: UnsafeMutablePointer<GtkWidget>?) {
        for effect in layer.effects ?? [] {
            switch effect {
            case .matrix(let values):
                if values.count == 20 { tepui_cairo_layer_matrix(picture, values) }
            case .blur(let radius):
                tepui_cairo_layer_blur(picture, radius)
            case .shadow(let shadow):
                let (r, g, b, a) = resolvedCanvasRGBA(shadow.color, widget: widget)
                tepui_cairo_layer_shadow(
                    picture, r, g, b, a, shadow.radius, shadow.x, shadow.y, shadow.isAbove ? 1 : 0, shadow.isAlone ? 1 : 0, shadow.isInverse ? 1 : 0)
            case .threshold(let from, let to, let color):
                let (r, g, b, a) = resolvedCanvasRGBA(color, widget: widget)
                tepui_cairo_layer_threshold(picture, from, to, r, g, b, a)
            }
        }
        let operation = switch layer.blendMode {
        case "clear": CAIRO_OPERATOR_CLEAR
        case "copy": CAIRO_OPERATOR_SOURCE
        case "sourceIn": CAIRO_OPERATOR_IN
        case "sourceOut": CAIRO_OPERATOR_OUT
        case "sourceAtop": CAIRO_OPERATOR_ATOP
        case "destinationOver": CAIRO_OPERATOR_DEST_OVER
        case "destinationIn": CAIRO_OPERATOR_DEST_IN
        case "destinationOut": CAIRO_OPERATOR_DEST_OUT
        case "destinationAtop": CAIRO_OPERATOR_DEST_ATOP
        case "xor": CAIRO_OPERATOR_XOR
        case "plusLighter": CAIRO_OPERATOR_ADD
        case "multiply": CAIRO_OPERATOR_MULTIPLY
        case "screen": CAIRO_OPERATOR_SCREEN
        case "overlay": CAIRO_OPERATOR_OVERLAY
        case "darken", "plusDarker": CAIRO_OPERATOR_DARKEN // Cairo has no sum that gets darker
        case "lighten": CAIRO_OPERATOR_LIGHTEN
        case "colorDodge": CAIRO_OPERATOR_COLOR_DODGE
        case "colorBurn": CAIRO_OPERATOR_COLOR_BURN
        case "hardLight": CAIRO_OPERATOR_HARD_LIGHT
        case "softLight": CAIRO_OPERATOR_SOFT_LIGHT
        case "difference": CAIRO_OPERATOR_DIFFERENCE
        case "exclusion": CAIRO_OPERATOR_EXCLUSION
        case "hue": CAIRO_OPERATOR_HSL_HUE
        case "saturation": CAIRO_OPERATOR_HSL_SATURATION
        case "color": CAIRO_OPERATOR_HSL_COLOR
        case "luminosity": CAIRO_OPERATOR_HSL_LUMINOSITY
        default: CAIRO_OPERATOR_OVER
        }
        tepui_cairo_layer_end(below, picture, layer.opacity ?? 1, Int32(operation.rawValue))
    }

    private func strokeCairoPath(_ stroke: CanvasStroke, cr: OpaquePointer) {
        let ends = stroke.ends
        tepui_cairo_set_line_width(cr, stroke.lineWidth)
        tepui_cairo_set_line_ends(
            cr, ends?.cap == .round ? 1 : ends?.cap == .square ? 2 : 0, ends?.join == .round ? 1 : ends?.join == .bevel ? 2 : 0,
            ends?.miterLimit ?? 10)
        tepui_cairo_set_dash(cr, stroke.dash, Int32(stroke.dash.count), stroke.dash.isEmpty ? 0 : ends?.dashPhase ?? 0)
        tepui_cairo_stroke(cr)
        tepui_cairo_set_dash(cr, nil, 0, 0)
    }

    private func traceCairoPath(_ elements: [Path.Command], cr: OpaquePointer) {
        var currentPoint = LayoutPoint(x: 0, y: 0)
        for element in elements {
            switch element {
            case .move(let pt):
                tepui_cairo_move_to(cr, pt.x, pt.y)
                currentPoint = pt
            case .line(let pt):
                tepui_cairo_line_to(cr, pt.x, pt.y)
                currentPoint = pt
            case .rect(let r):
                tepui_cairo_rect(cr, r.origin.x, r.origin.y, r.size.width, r.size.height)
            case .roundedRect(let r, let cornerRadius):
                tepui_cairo_rounded_rect(cr, r.origin.x, r.origin.y, r.size.width, r.size.height, cornerRadius, cornerRadius)
            case .ellipse(let r):
                tepui_cairo_ellipse(cr, r.origin.x, r.origin.y, r.size.width, r.size.height)
            case .arc(let center, let radius, let start, let end, let clockwise):
                tepui_cairo_arc_dir(cr, center.x, center.y, radius, start, end, clockwise ? 1 : 0)
            case .quadCurve(let end, let control):
                // Elevate quadratic Bezier (P0, Q, P2) to cubic Bezier (C1, C2, P2).
                let c1x = currentPoint.x + (2.0 / 3.0) * (control.x - currentPoint.x)
                let c1y = currentPoint.y + (2.0 / 3.0) * (control.y - currentPoint.y)
                let c2x = end.x + (2.0 / 3.0) * (control.x - end.x)
                let c2y = end.y + (2.0 / 3.0) * (control.y - end.y)
                tepui_cairo_curve_to(cr, c1x, c1y, c2x, c2y, end.x, end.y)
                currentPoint = end
            case .curve(let end, let c1, let c2):
                tepui_cairo_curve_to(cr, c1.x, c1.y, c2.x, c2.y, end.x, end.y)
                currentPoint = end
            case .closeSubpath:
                tepui_cairo_close_path(cr)
            }
        }
    }
    #endif
}
