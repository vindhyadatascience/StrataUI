import TepCore

#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
#endif

/// Builds scoped GTK4 CSS rules for a widget from its `WidgetProperties`.
/// Exposed publicly so styling output can be unit-tested on macOS, Linux, and Windows.
public enum GTK4StyleRenderer {
    public static func cssClass(for handle: WidgetHandle) -> String {
        "tepui-w-\(handle.rawValue)"
    }

    public static func cssRules(for properties: WidgetProperties, handle: WidgetHandle) -> String {
        var declarations: [String] = []

        if let font = properties.font {
            declarations.append("font-size: \(Int(font.pointSize))pt;")
            declarations.append("font-weight: \(cssFontWeight(font.fontWeight));")
            if font.design == .monospaced {
                declarations.append("font-family: monospace;")
            } else if font.design == .serif {
                declarations.append("font-family: serif;")
            }
        }
        if properties.isBold == true {
            declarations.append("font-weight: 700;")
        }
        if properties.isItalic == true {
            declarations.append("font-style: italic;")
        }

        if let fg = properties.foregroundColor, fg.semantic != .primary || fg.opacity < 0.999 {
            declarations.append("color: \(cssColor(fg));")
        }

        if let bg = properties.backgroundColor ?? properties.color {
            declarations.append("background-color: \(cssColor(bg));")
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
            let direction = cssGradientDirection(
                start: properties.gradientStart,
                end: properties.gradientEnd
            )
            declarations.append("background-image: linear-gradient(\(direction), \(stopCSS));")
        }

        if let borderColor = properties.borderColor ?? properties.strokeColor,
           let borderWidth = properties.borderWidth ?? properties.strokeWidth {
            declarations.append("border: \(Int(borderWidth.rounded()))px solid \(cssColor(borderColor));")
        }

        if properties.shapeKind == "circle" || properties.shapeKind == "capsule" {
            declarations.append("border-radius: 9999px;")
        } else if let radius = properties.cornerRadius, radius > 0 {
            declarations.append("border-radius: \(Int(min(radius, 999).rounded()))px;")
        }

        if let shadowRadius = properties.shadowRadius, shadowRadius > 0 {
            let sx = Int((properties.shadowX ?? 0).rounded())
            let sy = Int((properties.shadowY ?? 0).rounded())
            let sr = Int(shadowRadius.rounded())
            let sc = cssColor(properties.shadowColor ?? .black)
            declarations.append("box-shadow: \(sx)px \(sy)px \(sr)px \(sc);")
        }

        if let animName = properties.animationName, !animName.isEmpty {
            let ms = animationDurationMs(for: animName)
            let timing = animName.hasPrefix("linear") ? "linear" : "ease-in-out"
            declarations.append("transition: opacity \(ms)ms \(timing), background-color \(ms)ms \(timing), color \(ms)ms \(timing);")
        }

        let cls = cssClass(for: handle)
        var blocks: [String] = []
        if !declarations.isEmpty {
            blocks.append(".\(cls) { \(declarations.joined(separator: " ")) }")
        }
        if let tint = properties.tintColor {
            let tintCSS = cssColor(tint)
            blocks.append(".\(cls):checked, .\(cls) highlight, .\(cls) progress { background-color: \(tintCSS); }")
        }
        return blocks.joined(separator: " ")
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

    private static func cssFontWeight(_ weight: Font.Weight) -> Int {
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
    public static func cssColor(_ color: ColorValue) -> String {
        switch color.semantic {
        case .primary:
            return color.opacity < 0.999 ? "alpha(@window_fg_color, \(color.opacity))" : "@window_fg_color"
        case .secondary:
            return "alpha(@window_fg_color, 0.55)"
        case .tertiary:
            let alpha = color.opacity < 0.4 ? color.opacity : 0.38
            return "alpha(@window_fg_color, \(alpha))"
        case .accent:
            return color.opacity < 0.999 ? "alpha(@accent_color, \(color.opacity))" : "@accent_color"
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

    /// Whether a live GTK4 display server is initialized and backing widget handles.
    public private(set) var isLiveDisplayActive: Bool = false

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

    /// Maps a semantic SF Symbol name to its Freedesktop / GNOME icon-theme name.
    public static func freedesktopIconName(for systemName: String) -> String {
        SemanticSymbol.lookup(systemName).freedesktopIconName
    }

    private var nextID: UInt64 = 1
    private var liveWidgets: [WidgetHandle: WidgetDescriptor] = [:]
    private var childMap: [WidgetHandle: [WidgetHandle]] = [:]
    private var rootHandle: WidgetHandle?

    private var actions: [WidgetHandle: @MainActor () -> Void] = [:]
    private var boolHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var textHandlers: [WidgetHandle: @MainActor (String) -> Void] = [:]
    private var doubleHandlers: [WidgetHandle: @MainActor (Double) -> Void] = [:]
    private var selectionHandlers: [WidgetHandle: @MainActor (Int) -> Void] = [:]
    private var dropHandlers: [WidgetHandle: @MainActor ([String]) -> Bool] = [:]
    private var hoverHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]

    /// Suppresses GTK signal re-entrancy while programmatically mutating widget properties.
    private var isApplyingProperties: Bool = false

    #if os(Linux) && canImport(CGTK4Adwaita)
    var nativePointers: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var callbackContexts: [WidgetHandle: GTKCallbackContext] = [:]
    private var clickSignalIDs: [WidgetHandle: gulong] = [:]
    private var boolSignalIDs: [WidgetHandle: gulong] = [:]
    private var textSignalIDs: [WidgetHandle: gulong] = [:]
    private var doubleSignalIDs: [WidgetHandle: gulong] = [:]
    private var selectionSignalIDs: [WidgetHandle: gulong] = [:]
    private var lastDropdownOptions: [WidgetHandle: [String]] = [:]
    private var tabSwitcherBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var tabContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var commandMenuBarBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var commandMenuContentBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    private var tableHeaderBoxes: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    var onRootChanged: ((UnsafeMutablePointer<GtkWidget>?) -> Void)?
    #endif

    public init(enableLiveDisplay: Bool = true) {
        #if os(Linux) && canImport(CGTK4Adwaita)
        if enableLiveDisplay {
            self.isLiveDisplayActive = tepui_gtk_init_headless_safe() != 0
        }
        #else
        _ = enableLiveDisplay
        #endif
    }

    public func createWidget(_ descriptor: WidgetDescriptor) -> WidgetHandle {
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
        liveWidgets[handle] = descriptor
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive, let ptr = nativePointers[handle] {
            applyNativeProperties(descriptor, handle: handle, to: ptr)
        }
        #endif
    }

    public func destroyWidget(_ handle: WidgetHandle) {
        liveWidgets.removeValue(forKey: handle)
        childMap.removeValue(forKey: handle)
        actions.removeValue(forKey: handle)
        boolHandlers.removeValue(forKey: handle)
        textHandlers.removeValue(forKey: handle)
        doubleHandlers.removeValue(forKey: handle)
        selectionHandlers.removeValue(forKey: handle)
        dropHandlers.removeValue(forKey: handle)
        hoverHandlers.removeValue(forKey: handle)

        #if os(Linux) && canImport(CGTK4Adwaita)
        if let ptr = nativePointers.removeValue(forKey: handle) {
            if let id = clickSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(ptr, id)
            }
            if let id = boolSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(ptr, id)
            }
            if let id = textSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(ptr, id)
            }
            if let id = doubleSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(ptr, id)
            }
            if let id = selectionSignalIDs.removeValue(forKey: handle) {
                tepui_disconnect_handler(ptr, id)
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
        #endif
    }

    public func setChildren(_ children: [WidgetHandle], of parent: WidgetHandle) {
        childMap[parent] = children
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let parentPtr = nativePointers[parent],
              let descriptor = liveWidgets[parent] else {
            return
        }
        let childPtrs: [UnsafeMutablePointer<GtkWidget>?] = children.map { nativePointers[$0] }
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
                var layout: [UnsafeMutablePointer<GtkWidget>?] = [newBar, sep, newContent]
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
            let specs = GTK4StyleRenderer.tableColumnLayout(for: descriptor.properties)
            var tableItems: [UnsafeMutablePointer<GtkWidget>?] = []
            if !specs.isEmpty, let headerBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12) {
                tepui_widget_add_css_class(headerBox, "heading")
                var headerLabels: [UnsafeMutablePointer<GtkWidget>?] = []
                for spec in specs {
                    if let lbl = gtk_label_new(spec.title) {
                        tepui_label_set_alignment(lbl, 0)
                        if let w = spec.fixedWidth {
                            tepui_widget_set_size_request(lbl, Int32(w), -1)
                        } else {
                            gtk_widget_set_hexpand(lbl, 1)
                        }
                        headerLabels.append(lbl)
                    }
                }
                headerLabels.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(headerBox, buf.baseAddress, Int32(buf.count))
                }
                tableHeaderBoxes[parent] = headerBox
                tableItems.append(headerBox)
                if let sep = gtk_separator_new(GTK_ORIENTATION_HORIZONTAL) {
                    tableItems.append(sep)
                }
            }
            for rowHandle in children {
                let rowCells = childMap[rowHandle] ?? []
                for (cellIdx, cellHandle) in rowCells.enumerated() where cellIdx < specs.count {
                    if let cellPtr = nativePointers[cellHandle] {
                        if let w = specs[cellIdx].fixedWidth {
                            tepui_widget_set_size_request(cellPtr, Int32(w), -1)
                            gtk_widget_set_hexpand(cellPtr, 0)
                        } else {
                            gtk_widget_set_hexpand(cellPtr, 1)
                        }
                    }
                }
                tableItems.append(nativePointers[rowHandle])
            }
            tableItems.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .vStack, .hStack, .grid, .gridRow, .lazyVGrid, .lazyHGrid, .tableRow, .form, .group, .section, .navigationStack, .sheet, .popover, .alert, .confirmationDialog, .contextMenu, .swipeActions, .inspector:
            childPtrs.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .toolbar:
            var leading: [UnsafeMutablePointer<GtkWidget>?] = []
            var principal: [UnsafeMutablePointer<GtkWidget>?] = []
            var trailing: [UnsafeMutablePointer<GtkWidget>?] = []
            var content: [UnsafeMutablePointer<GtkWidget>?] = []
            var bottom: [UnsafeMutablePointer<GtkWidget>?] = []
            for handle in children {
                guard let ptr = nativePointers[handle] else { continue }
                if let placement = liveWidgets[handle]?.properties.toolbarPlacement {
                    switch GTK4StyleRenderer.toolbarSlot(for: placement) {
                    case "leading": leading.append(ptr)
                    case "principal": principal.append(ptr)
                    case "trailing": trailing.append(ptr)
                    case "bottom": bottom.append(ptr)
                    default: break // hidden (e.g. .keyboard on desktop)
                    }
                } else {
                    content.append(ptr)
                }
            }
            let ordered = leading + principal + trailing + content + bottom
            ordered.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .tabView:
            if let contentBox = tabContentBoxes[parent] {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(contentBox, buf.baseAddress, Int32(buf.count))
                }
            } else {
                childPtrs.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
                }
            }
        case .menu:
            if let menuBox = tepui_menu_button_get_box(parentPtr) {
                childPtrs.withUnsafeBufferPointer { buf in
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
        case .scrollView:
            tepui_scrolled_window_set_child(parentPtr, childPtrs.first ?? nil)
        case .groupBox:
            tepui_frame_set_child(parentPtr, childPtrs.first ?? nil)
        case .disclosureGroup:
            tepui_expander_set_child(parentPtr, childPtrs.first ?? nil)
        case .button, .navigationLink:
            if let first = childPtrs.first ?? nil {
                tepui_button_set_child(parentPtr, first)
            }
        case .navigationSplitView:
            let sidebar = childPtrs.count > 0 ? childPtrs[0] : nil
            let detail = childPtrs.count > 1 ? childPtrs[1] : nil
            let detailTitle = children.count > 1 ? liveWidgets[children[1]]?.properties.navigationTitle : nil
            tepui_split_view_set_panes(parentPtr, sidebar, "Sidebar", detail, detailTitle ?? "Detail")
        default:
            break
        }
        #endif
    }

    public func setRoot(_ handle: WidgetHandle?) {
        rootHandle = handle
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive {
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
            } else if kind == .textField {
                let signalID = tepui_connect_entry_activate(ptr, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeClick(box.handle)
                    }
                }, rawCtx)
                clickSignalIDs[handle] = signalID
            } else if kind == .group {
                tepui_connect_tap_gesture(ptr, { raw in
                    guard let raw else { return }
                    let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                    MainActor.assumeIsolated {
                        box.backend?.handleNativeClick(box.handle)
                    }
                }, rawCtx)
            }
        } else if kind == .group {
            tepui_disconnect_tap_gesture(ptr)
        }
        #endif
    }

    public func setBoolChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        boolHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              liveWidgets[handle]?.kind == .toggle,
              let ctx = callbackContexts[handle] else {
            return
        }
        if let oldID = boolSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(ptr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let signalID = tepui_connect_switch_active(ptr, { raw, active in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeBoolChange(box.handle, isOn: active != 0)
                }
            }, rawCtx)
            boolSignalIDs[handle] = signalID
        }
        #endif
    }

    public func setTextChanged(_ handler: (@MainActor (String) -> Void)?, for handle: WidgetHandle) {
        textHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              let kind = liveWidgets[handle]?.kind,
              kind == .textField || kind == .secureField || kind == .searchBar,
              let ctx = callbackContexts[handle] else {
            return
        }
        if let oldID = textSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(ptr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let signalID = tepui_connect_editable_changed(ptr, { raw, cStr in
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
              liveWidgets[handle]?.kind == .slider,
              let ctx = callbackContexts[handle] else {
            return
        }
        if let oldID = doubleSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(ptr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let signalID = tepui_connect_range_changed(ptr, { raw, val in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeDoubleChange(box.handle, value: val)
                }
            }, rawCtx)
            doubleSignalIDs[handle] = signalID
        }
        #endif
    }

    public func setSelectionChanged(_ handler: (@MainActor (Int) -> Void)?, for handle: WidgetHandle) {
        selectionHandlers[handle] = handler
        #if os(Linux) && canImport(CGTK4Adwaita)
        guard isLiveDisplayActive,
              let ptr = nativePointers[handle],
              liveWidgets[handle]?.kind == .picker,
              let ctx = callbackContexts[handle] else {
            return
        }
        if let oldID = selectionSignalIDs.removeValue(forKey: handle) {
            tepui_disconnect_handler(ptr, oldID)
        }
        if handler != nil {
            let rawCtx = Unmanaged.passUnretained(ctx).toOpaque()
            let signalID = tepui_connect_dropdown_selected(ptr, { raw, selected in
                guard let raw else { return }
                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated {
                    box.backend?.handleNativeSelectionChange(box.handle, index: Int(selected))
                }
            }, rawCtx)
            selectionSignalIDs[handle] = signalID
        }
        #endif
    }

    public func setDropReceived(_ handler: (@MainActor ([String]) -> Bool)?, for handle: WidgetHandle) {
        dropHandlers[handle] = handler
    }

    public func setHoverChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        hoverHandlers[handle] = handler
    }

    @discardableResult
    public func dispatchDrop(_ items: [String], on handle: WidgetHandle) -> Bool {
        dropHandlers[handle]?(items) ?? false
    }

    public func dispatchHoverChange(_ isHovering: Bool, on handle: WidgetHandle) {
        hoverHandlers[handle]?(isHovering)
    }

    public func measureWidget(_ handle: WidgetHandle, proposal: ProposedViewSize) -> LayoutSize {
        guard let descriptor = liveWidgets[handle] else {
            return .zero
        }
        return DefaultMetricEstimator.estimate(descriptor: descriptor, proposal: proposal)
    }

    public func scheduleFlush(_ callback: @escaping @MainActor () -> Void) {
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
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .toggle else { return nil }
        return tepui_switch_get_active(ptr) != 0
    }

    public func liveEntryText(for handle: WidgetHandle) -> String? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .textField else { return nil }
        return String(cString: tepui_entry_get_text(ptr))
    }

    /// Emits a real GTK4 `"clicked"` signal on the live `GtkButton`.
    public func emitNativeClick(for handle: WidgetHandle) {
        if let ptr = nativePointers[handle] {
            tepui_simulate_button_click(ptr)
        }
    }

    /// Mutates the live `GtkSwitch` as a user interaction (emitting `"notify::active"`).
    public func emitNativeSwitchToggle(for handle: WidgetHandle, isOn: Bool) {
        if let ptr = nativePointers[handle] {
            tepui_switch_set_active(ptr, isOn ? 1 : 0)
        }
    }

    /// Mutates the live `GtkEntry` as a user edit (emitting `"changed"`).
    public func emitNativeTextEdit(for handle: WidgetHandle, text: String) {
        if let ptr = nativePointers[handle] {
            tepui_entry_set_text(ptr, text)
        }
    }

    public func liveDropDownSelected(for handle: WidgetHandle) -> Int? {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .picker else { return nil }
        return Int(tepui_dropdown_get_selected(ptr))
    }

    public func emitNativeDropDownSelect(for handle: WidgetHandle, index: Int) {
        if let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .picker {
            tepui_dropdown_set_selected(ptr, guint(max(0, index)))
        }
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

    /// Emits a real GTK4 `"clicked"` signal on the `index`-th tab button of a live `TabView`.
    public func emitNativeTabSelect(for handle: WidgetHandle, index: Int) {
        guard let switcher = tabSwitcherBoxes[handle],
              let btn = tepui_box_nth_child(switcher, Int32(index)) else { return }
        tepui_simulate_button_click(btn)
    }

    public func liveImageHasTexture(for handle: WidgetHandle) -> Bool {
        guard let ptr = nativePointers[handle], liveWidgets[handle]?.kind == .image else { return false }
        return tepui_image_has_paintable(ptr) != 0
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
    #endif

    // MARK: - Signal Handlers

    private func handleNativeClick(_ handle: WidgetHandle) {
        guard !isApplyingProperties else { return }
        actions[handle]?()
    }

    private func handleNativeBoolChange(_ handle: WidgetHandle, isOn: Bool) {
        guard !isApplyingProperties else { return }
        boolHandlers[handle]?(isOn)
    }

    private func handleNativeTextChange(_ handle: WidgetHandle, text: String) {
        guard !isApplyingProperties else { return }
        textHandlers[handle]?(text)
    }

    private func handleNativeDoubleChange(_ handle: WidgetHandle, value: Double) {
        guard !isApplyingProperties else { return }
        doubleHandlers[handle]?(value)
    }

    private func handleNativeSelectionChange(_ handle: WidgetHandle, index: Int) {
        guard !isApplyingProperties else { return }
        selectionHandlers[handle]?(index)
    }

    // MARK: - Live Linux GTK4 + libadwaita C Interop

    #if os(Linux) && canImport(CGTK4Adwaita)
    private func allocateNativeWidget(for descriptor: WidgetDescriptor) -> UnsafeMutablePointer<GtkWidget>? {
        switch descriptor.kind {
        case .text:
            return gtk_label_new(descriptor.properties.text ?? "")
        case .button:
            return gtk_button_new_with_label(descriptor.properties.title ?? "")
        case .toggle:
            return gtk_switch_new()
        case .textField:
            return gtk_entry_new()
        case .secureField:
            return gtk_password_entry_new()
        case .textEditor:
            return gtk_text_view_new()
        case .slider:
            let lo = descriptor.properties.rangeLower ?? 0
            let hi = descriptor.properties.rangeUpper ?? 1
            let step = descriptor.properties.stepValue ?? ((hi - lo) / 100.0)
            return gtk_scale_new_with_range(GTK_ORIENTATION_HORIZONTAL, lo, hi, max(0.001, step))
        case .stepper:
            let lo = descriptor.properties.rangeLower ?? -1_000_000
            let hi = descriptor.properties.rangeUpper ?? 1_000_000
            let step = descriptor.properties.stepValue ?? 1
            return gtk_spin_button_new_with_range(lo, hi, max(0.001, step))
        case .link:
            return gtk_link_button_new_with_label(
                descriptor.properties.urlString ?? "https://example.com",
                descriptor.properties.title ?? ""
            )
        case .image:
            let icon = Self.freedesktopIconName(for: descriptor.properties.systemImage ?? "")
            return gtk_image_new_from_icon_name(icon)
        case .progress:
            if descriptor.properties.doubleValue != nil {
                return gtk_progress_bar_new()
            }
            let spinner = gtk_spinner_new()
            if let spinner {
                tepui_spinner_start(spinner)
            }
            return spinner
        case .gauge:
            return gtk_level_bar_new()
        case .divider:
            return gtk_separator_new(GTK_ORIENTATION_HORIZONTAL)
        case .spacer:
            let spacer = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0)
            if let spacer {
                gtk_widget_set_hexpand(spacer, 1)
                gtk_widget_set_vexpand(spacer, 1)
            }
            return spacer
        case .color, .shape, .linearGradient, .radialGradient:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0)
        case .canvas:
            return gtk_drawing_area_new()
        case .nativeHost:
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)
        case .picker:
            return tepui_dropdown_new()
        case .datePicker:
            return gtk_calendar_new()
        case .colorPicker:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 4)
        case .menu:
            return tepui_menu_button_new(descriptor.properties.title ?? "Menu")
        case .contentUnavailable:
            return adw_status_page_new()
        case .vStack, .grid, .lazyVGrid, .table, .form, .section, .group, .navigationStack, .toolbar, .sheet, .popover, .alert, .confirmationDialog, .contextMenu, .swipeActions:
            let spacing = Int32(descriptor.properties.spacing ?? 8)
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, spacing)
        case .tabView:
            // Adaptive container: outer box orientation flips between horizontal (sidebar + content)
            // and vertical (top tab bar + content) according to tabViewStyleName.
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8)
        case .hStack, .gridRow, .lazyHGrid, .inspector, .tableRow:
            let spacing = Int32(descriptor.properties.spacing ?? 8)
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, spacing)
        case .hSplitView:
            return gtk_paned_new(GTK_ORIENTATION_HORIZONTAL)
        case .vSplitView:
            return gtk_paned_new(GTK_ORIENTATION_VERTICAL)
        case .searchBar:
            return gtk_search_entry_new()
        case .zStack:
            return gtk_overlay_new()
        case .scrollView:
            return gtk_scrolled_window_new()
        case .list:
            return gtk_list_box_new()
        case .disclosureGroup:
            return gtk_expander_new(descriptor.properties.title ?? "")
        case .groupBox:
            return gtk_frame_new(descriptor.properties.title)
        case .navigationSplitView:
            return adw_navigation_split_view_new()
        case .navigationLink:
            return gtk_button_new_with_label(descriptor.properties.title ?? "")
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
        switch descriptor.kind {
        case .text:
            let baseText = props.text ?? ""
            let displayText = if let badge = props.badgeText, !badge.isEmpty {
                "\(baseText) (\(badge))"
            } else {
                baseText
            }
            tepui_label_set_text(ptr, displayText)
            if let textAlignment = props.textAlignment {
                let code: Int32 = switch textAlignment {
                case .center: 1
                case .trailing: 2
                case .leading: 0
                }
                tepui_label_set_alignment(ptr, code)
            }
        case .button, .navigationLink:
            if let title = props.title {
                tepui_button_set_label(ptr, title)
            }
            let isDestructive = props.buttonRole == "destructive"
            let isProminent = props.buttonStyleName == "borderedProminent" || props.buttonStyleName == "glassProminent"
            tepui_button_apply_style(ptr, isProminent ? 1 : 0, isDestructive ? 1 : 0)
        case .toggle:
            tepui_switch_set_active(ptr, (props.isOn ?? false) ? 1 : 0)
        case .textField:
            let current = String(cString: tepui_entry_get_text(ptr))
            let desired = props.text ?? ""
            if current != desired {
                tepui_entry_set_text(ptr, desired)
            }
            tepui_entry_set_placeholder(ptr, props.placeholder)
            if props.textFieldStyleName == "plain" {
                tepui_widget_add_css_class(ptr, "flat")
            }
        case .secureField, .searchBar:
            let current = String(cString: tepui_entry_get_text(ptr))
            let desired = props.text ?? ""
            if current != desired {
                tepui_entry_set_text(ptr, desired)
            }
        case .picker:
            let options = props.options ?? []
            if lastDropdownOptions[handle] != options {
                lastDropdownOptions[handle] = options
                Self.withCStringArray(options) { ptrs in
                    ptrs.withUnsafeBufferPointer { arrBuf in
                        tepui_dropdown_set_options(ptr, arrBuf.baseAddress, Int32(arrBuf.count))
                    }
                }
            }
            if let selected = props.selectedIndex, selected >= 0 {
                tepui_dropdown_set_selected(ptr, guint(selected))
            }
        case .progress:
            if let value = props.doubleValue {
                let total = props.rangeUpper ?? 1.0
                let fraction = total > 0 ? (value / total) : 0
                tepui_progress_bar_set_fraction(ptr, fraction)
            }
        case .gauge:
            let lo = props.rangeLower ?? 0
            let hi = props.rangeUpper ?? 1
            let val = props.doubleValue ?? lo
            tepui_level_bar_configure(ptr, lo, hi, val)
        case .canvas:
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
        case .slider:
            if let val = props.doubleValue {
                tepui_range_set_value(ptr, val)
            }
        case .stepper:
            if let val = props.doubleValue {
                tepui_spin_button_set_value(ptr, val)
            }
        case .disclosureGroup:
            tepui_expander_set_expanded(ptr, (props.isExpanded ?? true) ? 1 : 0)
        case .contentUnavailable:
            let icon = Self.freedesktopIconName(for: props.systemImage ?? "info.circle")
            tepui_status_page_configure(ptr, props.title ?? "", props.subtitle ?? "", icon)
        case .image:
            if let rawData = props.imageData, !rawData.isEmpty {
                rawData.withUnsafeBytes { rawBuf in
                    if let base = rawBuf.bindMemory(to: UInt8.self).baseAddress {
                        _ = tepui_image_set_from_bytes(ptr, base, gsize(rawBuf.count))
                    }
                }
            } else {
                let icon = Self.freedesktopIconName(for: props.systemImage ?? "")
                tepui_image_set_icon(ptr, icon)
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
        case .menu:
            tepui_menu_button_set_label(ptr, props.title ?? "Menu")
            if props.isCommandMenu == true {
                tepui_widget_add_css_class(ptr, "flat")
            }
        case .list:
            if props.listStyleName == "inset" || props.listStyleName == "insetGrouped" || props.listStyleName == "grouped" {
                tepui_widget_add_css_class(ptr, "boxed-list")
            }
        case .vStack, .hStack:
            if let spacing = props.spacing {
                tepui_box_set_spacing(ptr, Int32(spacing))
            }
        case .tabView:
            let useTopBar = props.tabViewStyleName == "tabBarOnly" || props.tabViewStyleName == "page"
            tepui_box_set_orientation(ptr, useTopBar ? 0 : 1)
            let switcher: UnsafeMutablePointer<GtkWidget>
            let contentBox: UnsafeMutablePointer<GtkWidget>
            if let existingSwitcher = tabSwitcherBoxes[handle], let existingContent = tabContentBoxes[handle] {
                switcher = existingSwitcher
                contentBox = existingContent
            } else {
                guard let newSwitcher = gtk_box_new(useTopBar ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, 4),
                      let newContent = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0) else {
                    break
                }
                gtk_widget_set_hexpand(newContent, 1)
                gtk_widget_set_vexpand(newContent, 1)
                var pair: [UnsafeMutablePointer<GtkWidget>?] = [newSwitcher, newContent]
                pair.withUnsafeBufferPointer { buf in
                    tepui_box_clear_and_append(ptr, buf.baseAddress, Int32(buf.count))
                }
                tabSwitcherBoxes[handle] = newSwitcher
                tabContentBoxes[handle] = newContent
                switcher = newSwitcher
                contentBox = newContent
            }
            _ = contentBox
            tepui_box_set_orientation(switcher, useTopBar ? 1 : 0)
            let options = props.options ?? []
            let icons = props.tabIcons ?? []
            let badges = props.tabBadges ?? []
            let selectedIndex = props.selectedIndex ?? 0
            let rawCtx = callbackContexts[handle].map { Unmanaged.passUnretained($0).toOpaque() }
            var buttons: [UnsafeMutablePointer<GtkWidget>?] = []
            for (idx, title) in options.enumerated() {
                let rawIcon = idx < icons.count ? icons[idx] : ""
                let iconName = rawIcon.isEmpty ? "" : Self.freedesktopIconName(for: rawIcon)
                let badge = idx < badges.count ? badges[idx] : ""
                let displayTitle = badge.isEmpty ? title : "\(title) (\(badge))"
                let btn = displayTitle.withCString { titlePtr in
                    iconName.withCString { iconPtr in
                        tepui_tab_button_new(
                            titlePtr,
                            iconPtr,
                            idx == selectedIndex ? 1 : 0,
                            { raw, tabIdx in
                                guard let raw else { return }
                                let box = Unmanaged<GTKCallbackContext>.fromOpaque(raw).takeUnretainedValue()
                                MainActor.assumeIsolated {
                                    box.backend?.handleNativeSelectionChange(box.handle, index: Int(tabIdx))
                                }
                            },
                            rawCtx,
                            Int32(idx)
                        )
                    }
                }
                buttons.append(btn)
            }
            buttons.withUnsafeBufferPointer { buf in
                tepui_box_clear_and_append(switcher, buf.baseAddress, Int32(buf.count))
            }
        default:
            break
        }

        gtk_widget_set_sensitive(ptr, (props.isDisabled ?? false) ? 0 : 1)
        if props.isFocused == true {
            gtk_widget_grab_focus(ptr)
        }
        if let opacity = props.opacity {
            gtk_widget_set_opacity(ptr, opacity)
        }
        if let help = props.helpText, !help.isEmpty {
            gtk_widget_set_tooltip_text(ptr, help)
        }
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
            let finiteW = (frame.width ?? frame.minWidth).flatMap { $0.isFinite ? Int32($0.rounded()) : nil } ?? -1
            let finiteH = (frame.height ?? frame.minHeight).flatMap { $0.isFinite ? Int32($0.rounded()) : nil } ?? -1
            if finiteW > 0 || finiteH > 0 {
                tepui_widget_set_size_request(ptr, finiteW, finiteH)
            }
            if frame.maxWidth == .infinity || frame.maxHeight == .infinity {
                tepui_widget_set_expand(
                    ptr,
                    frame.maxWidth == .infinity ? 1 : 0,
                    frame.maxHeight == .infinity ? 1 : 0
                )
            }
            let align = frame.alignment
            if descriptor.kind == .text && props.textAlignment == nil && (finiteW > 0 || finiteH > 0) {
                let labelCode: Int32 = switch align.horizontal {
                case .leading, .listRowSeparatorLeading: 0
                case .center: 1
                case .trailing, .listRowSeparatorTrailing: 2
                }
                tepui_label_set_alignment(ptr, labelCode)
            }
            let hCode: Int32 = switch align.horizontal {
            case .leading, .listRowSeparatorLeading: 1
            case .center: 2
            case .trailing, .listRowSeparatorTrailing: 3
            }
            let vCode: Int32 = switch align.vertical {
            case .top, .firstTextBaseline: 1
            case .center: 2
            case .bottom, .lastTextBaseline: 3
            }
            tepui_widget_set_align(ptr, hCode, vCode)
        }

        let cssClass = GTK4StyleRenderer.cssClass(for: handle)
        let cssRules = GTK4StyleRenderer.cssRules(for: props, handle: handle)
        tepui_apply_widget_css(ptr, cssClass, cssRules)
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

    private func renderCairoCanvas(handle: WidgetHandle, cr: OpaquePointer) {
        guard let commands = liveWidgets[handle]?.properties.canvasCommands else { return }
        for command in commands {
            switch command {
            case .clip(let rect):
                tepui_cairo_clip_rect(cr, rect.origin.x, rect.origin.y, rect.size.width, rect.size.height)
            case .fill(let elements, let color):
                traceCairoPath(elements, cr: cr)
                tepui_cairo_set_rgba(cr, color.red, color.green, color.blue, color.opacity)
                tepui_cairo_fill(cr)
            case .stroke(let elements, let color, let lineWidth, _):
                traceCairoPath(elements, cr: cr)
                tepui_cairo_set_rgba(cr, color.red, color.green, color.blue, color.opacity)
                tepui_cairo_set_line_width(cr, lineWidth)
                tepui_cairo_stroke(cr)
            case .drawText:
                break
            }
        }
    }

    private func traceCairoPath(_ elements: [Path.Element], cr: OpaquePointer) {
        for element in elements {
            switch element {
            case .move(let pt):
                tepui_cairo_move_to(cr, pt.x, pt.y)
            case .line(let pt):
                tepui_cairo_line_to(cr, pt.x, pt.y)
            case .rect(let r), .roundedRect(let r, _):
                tepui_cairo_rect(cr, r.origin.x, r.origin.y, r.size.width, r.size.height)
            case .ellipse(let r):
                let radius = min(r.size.width, r.size.height) / 2.0
                tepui_cairo_arc(cr, r.origin.x + r.size.width / 2.0, r.origin.y + r.size.height / 2.0, radius, 0, .pi * 2.0)
            case .arc(let center, let radius, let start, let end, _):
                tepui_cairo_arc(cr, center.x, center.y, radius, start, end)
            case .quadCurve(let end, _), .curve(let end, _, _):
                tepui_cairo_line_to(cr, end.x, end.y)
            case .closeSubpath:
                tepui_cairo_close_path(cr)
            }
        }
    }
    #endif
}
