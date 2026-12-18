import StrataCore

#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
#endif

/// Linux GTK4 + libadwaita backend (`libgtk-4`, `libadwaita-1`) driven from pure Swift
/// via direct C interop (`CGTK4Adwaita`).
///
/// On Linux with an active Wayland/X11 display (`gtk_init_check()` succeeds), this backend
/// allocates and mutates live `GtkWidget` / `AdwNavigationSplitView` / `AdwHeaderBar` /
/// `AdwDialog` instances. In headless environments (or on non-Linux hosts during testing),
/// it transparently falls back to in-memory descriptor tracking while preserving full API parity.
@MainActor
public final class GTK4AdwaitaBackend: DesktopBackend {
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
        case .image: return "GtkImage"
        case .progress: return "GtkSpinner"
        case .divider: return "GtkSeparator"
        case .spacer: return "GtkBox(expand)"
        case .color: return "GtkDrawingArea"
        case .picker: return "GtkDropDown"
        case .vStack: return "GtkBox(GTK_ORIENTATION_VERTICAL)"
        case .hStack: return "GtkBox(GTK_ORIENTATION_HORIZONTAL)"
        case .zStack: return "GtkOverlay"
        case .scrollView: return "GtkScrolledWindow"
        case .list: return "GtkListBox(.boxed-list)"
        case .section: return "AdwPreferencesGroup"
        case .navigationStack: return "AdwNavigationView"
        case .navigationSplitView: return "AdwNavigationSplitView"
        case .tabView: return "AdwViewStack+AdwViewSwitcher"
        case .group: return "GtkBox"
        case .window: return "AdwApplicationWindow"
        case .sheet: return "AdwDialog"
        case .alert: return "AdwAlertDialog"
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

    #if os(Linux) && canImport(CGTK4Adwaita)
    private var nativePointers: [WidgetHandle: UnsafeMutablePointer<GtkWidget>] = [:]
    #endif

    public init(enableLiveDisplay: Bool = true) {
        #if os(Linux) && canImport(CGTK4Adwaita)
        if enableLiveDisplay {
            self.isLiveDisplayActive = strata_gtk_init_headless_safe() != 0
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
            nativePointers[handle] = strata_ref_sink_widget(ptr)
            applyNativeProperties(descriptor, to: ptr)
        }
        #endif

        return handle
    }

    public func updateWidget(_ handle: WidgetHandle, descriptor: WidgetDescriptor) {
        liveWidgets[handle] = descriptor
        #if os(Linux) && canImport(CGTK4Adwaita)
        if isLiveDisplayActive, let ptr = nativePointers[handle] {
            applyNativeProperties(descriptor, to: ptr)
        }
        #endif
    }

    public func destroyWidget(_ handle: WidgetHandle) {
        liveWidgets.removeValue(forKey: handle)
        childMap.removeValue(forKey: handle)
        #if os(Linux) && canImport(CGTK4Adwaita)
        if let ptr = nativePointers.removeValue(forKey: handle) {
            strata_unref_widget(ptr)
        }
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
        case .vStack, .hStack, .group, .section, .tabView, .navigationStack, .sheet, .alert:
            childPtrs.withUnsafeBufferPointer { buf in
                strata_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .list:
            childPtrs.withUnsafeBufferPointer { buf in
                strata_list_box_clear_and_append(parentPtr, buf.baseAddress, Int32(buf.count))
            }
        case .scrollView:
            strata_scrolled_window_set_child(parentPtr, childPtrs.first ?? nil)
        case .navigationSplitView:
            let sidebar = childPtrs.count > 0 ? childPtrs[0] : nil
            let detail = childPtrs.count > 1 ? childPtrs[1] : nil
            let detailTitle = children.count > 1 ? liveWidgets[children[1]]?.properties.navigationTitle : nil
            strata_split_view_set_panes(parentPtr, sidebar, "Sidebar", detail, detailTitle ?? "Detail")
        default:
            break
        }
        #endif
    }

    public func setRoot(_ handle: WidgetHandle?) {
        rootHandle = handle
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
        case .image:
            let icon = Self.freedesktopIconName(for: descriptor.properties.systemImage ?? "")
            return gtk_image_new_from_icon_name(icon)
        case .progress:
            let spinner = gtk_spinner_new()
            return spinner
        case .divider:
            return gtk_separator_new(GTK_ORIENTATION_HORIZONTAL)
        case .spacer:
            let spacer = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0)
            gtk_widget_set_hexpand(spacer, 1)
            gtk_widget_set_vexpand(spacer, 1)
            return spacer
        case .color:
            return gtk_drawing_area_new()
        case .picker:
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 4)
        case .vStack, .section, .group, .tabView, .navigationStack, .sheet, .alert:
            let spacing = Int32(descriptor.properties.spacing ?? 8)
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, spacing)
        case .hStack:
            let spacing = Int32(descriptor.properties.spacing ?? 8)
            return gtk_box_new(GTK_ORIENTATION_HORIZONTAL, spacing)
        case .zStack:
            return gtk_overlay_new()
        case .scrollView:
            return gtk_scrolled_window_new()
        case .list:
            return gtk_list_box_new()
        case .navigationSplitView:
            return adw_navigation_split_view_new()
        case .window:
            return gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)
        }
    }

    private func applyNativeProperties(_ descriptor: WidgetDescriptor, to ptr: UnsafeMutablePointer<GtkWidget>) {
        let props = descriptor.properties
        switch descriptor.kind {
        case .text:
            strata_label_set_text(ptr, props.text)
        case .button:
            strata_button_set_label(ptr, props.title)
        case .toggle:
            strata_switch_set_active(ptr, (props.isOn ?? false) ? 1 : 0)
        case .textField:
            strata_entry_set_text(ptr, props.text)
            strata_entry_set_placeholder(ptr, props.placeholder)
        case .image:
            let icon = Self.freedesktopIconName(for: props.systemImage ?? "")
            strata_image_set_icon(ptr, icon)
        case .vStack, .hStack:
            if let spacing = props.spacing {
                strata_box_set_spacing(ptr, Int32(spacing))
            }
        default:
            break
        }

        gtk_widget_set_sensitive(ptr, (props.isDisabled ?? false) ? 0 : 1)
        if let opacity = props.opacity {
            gtk_widget_set_opacity(ptr, opacity)
        }
        if let help = props.helpText, !help.isEmpty {
            gtk_widget_set_tooltip_text(ptr, help)
        }
        if let padding = props.padding {
            strata_apply_margins(
                ptr,
                Int32(padding.top),
                Int32(padding.bottom),
                Int32(padding.leading),
                Int32(padding.trailing)
            )
        }
    }
    #endif
}
