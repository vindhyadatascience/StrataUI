import Foundation
import TepCore

/// Batched mutation operation emitted by `WinUI3Backend` for live WinUI 3 visual tree reconciliation.
public enum WinUIMutation: Equatable, Sendable {
    case create(handle: WidgetHandle, descriptor: WidgetDescriptor)
    case update(handle: WidgetHandle, descriptor: WidgetDescriptor)
    case destroy(handle: WidgetHandle)
    case setChildren(parent: WidgetHandle, children: [WidgetHandle])
    case setRoot(handle: WidgetHandle?)
    case scrollIntoView(handle: WidgetHandle, anchor: UnitPoint?)
}

public struct WinUIInsetsPayload: Codable, Equatable, Sendable {
    public let left: Double
    public let top: Double
    public let right: Double
    public let bottom: Double

    public init(_ insets: EdgeInsets) {
        self.left = Double(insets.leading)
        self.top = Double(insets.top)
        self.right = Double(insets.trailing)
        self.bottom = Double(insets.bottom)
    }
}

/// A part of a text with a style of its own; what is absent is as in the rest of the widget.
/// A press on a `link` is sent back as `textChanged` with the link.
public struct WinUITextRunPayload: Codable, Equatable, Sendable {
    public let text: String
    public let fontSize: Double?
    public let fluentFontWeight: String?
    public let isItalic: Bool?
    public let isMonospaced: Bool?
    public let foregroundHex: String?
    public let backgroundHex: String?
    public let isUnderlined: Bool?
    public let isStruckThrough: Bool?
    public let tracking: Double?
    public let baselineOffset: Double?
    public let link: String?
    /// A symbol shown in place of `text`, as `fluentIcon` and `fluentGlyph` of a widget.
    public let fluentIcon: String?
    public let fluentGlyph: String?
    /// An image shown in place of `text`, by its name or path, and its size if a pixel of it isn't a point.
    public let imageName: String?
    public let imageWidth: Double?
    public let imageHeight: Double?

    public init(_ run: TextRun) {
        text = run.text
        fontSize = run.pointSize.map {
            WinUI3StyleRenderer.fluentFontSize(for: Font(style: run.textStyle, pointSize: $0))
        }
        fluentFontWeight = run.weight.map { WinUI3StyleRenderer.fluentFontWeight(for: $0) }
        isItalic = run.isItalic
        isMonospaced = run.isMonospaced
        foregroundHex = run.foregroundColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        backgroundHex = run.backgroundColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        isUnderlined = run.isUnderlined
        isStruckThrough = run.isStruckThrough
        tracking = run.tracking
        baselineOffset = run.baselineOffset
        link = run.link
        if case .systemSymbol(let name)? = run.image {
            let symbol = SemanticSymbol.lookup(name)
            (fluentIcon, fluentGlyph) = (symbol.fluentIconSpec, symbol.fluentGlyph)
        } else {
            (fluentIcon, fluentGlyph) = (nil, nil)
        }
        imageName = switch run.image {
        case .named(let name)?: name
        case .filePath(let path)?: path
        default: nil
        }
        (imageWidth, imageHeight) = (run.imageSize?.width, run.imageSize?.height)
    }
}

public struct WinUIGradientStopPayload: Codable, Equatable, Sendable {
    public let colorHex: String
    public let location: Double

    public init(_ stop: GradientStop) {
        self.colorHex = WinUI3StyleRenderer.fluentColorSpec(stop.color)
        self.location = stop.location
    }
}

public struct WinUIWidgetPayload: Codable, Equatable, Sendable {
    public let kind: String
    public let nativeControl: String
    public let text: String?
    public var textRuns: [WinUITextRunPayload]?
    public let showsTextRuns: Bool?
    /// Start and end in UTF-16 units; empty if the field decides, nil if the app doesn't ask.
    public let textSelection: [Int]?
    public let title: String?
    public let placeholder: String?
    public let subtitle: String?
    public let fluentGlyph: String?
    /// Fluent UI System Icons glyph (`r:`/`f:` + glyph), preferred over `fluentGlyph` when present.
    public let fluentIcon: String?
    public let isOn: Bool?
    public let hasDoubleValue: Bool?
    public let doubleValue: Double?
    public let rangeLower: Double?
    public let rangeUpper: Double?
    public let stepValue: Double?
    public let sliderDetails: SliderDetails?
    public let urlString: String?
    public let isExpanded: Bool?
    public let menuIndicatorHidden: Bool?
    public let scrollIndicatorsHidden: Bool?
    public let scrollDisabled: Bool?
    public let scrollSnap: String?
    public let scrollSnapX: Double?
    public let scrollSnapY: Double?
    public let scrollSnapsByOne: Bool?
    public let scrollLocksAxis: Bool?
    public let scrollBarFlashes: Int?
    public let isScrollTargetLayout: Bool?
    public let sectionHasHeaderView: Bool?
    public let isCollapsible: Bool?
    public let buttonRole: String?
    public let fluentButtonStyle: String?
    public let spacing: Double?
    /// Stack child alignment: "leading" | "center" | "trailing" (VStack, ZStack).
    public let horizontalAlignment: String?
    /// Stack child alignment: "top" | "center" | "bottom" (HStack, ZStack).
    public let verticalAlignment: String?
    /// For `spacer`: `Spacer(minLength:)`.
    public let minLength: Double?
    /// For `group`: "tap" | "longPress" | "refresh".
    public let gestureKind: String?
    /// Of a menu or swipe actions: tell of opening it (`boolChanged`), and its content comes.
    public let fillsWhenOpened: Bool?
    public let measuresIdealHeight: Bool?
    /// Whether the host sends `positionChanged` for this widget.
    public let reportsPosition: Bool?
    /// For a `group` that stands in for unbuilt rows: `LazyRowsSpan` as
    /// [group, first, count, builtFirst, builtCount, builtWidgets, total].
    public let lazyRows: [Int]?
    /// For `nativeHost`: the Swift type name of the `TepNativeViewRepresentable`.
    public let nativeViewType: String?
    /// For `nativeHost`: what its C# factory gets to show.
    public let nativeViewData: [String: String]?
    public let padding: WinUIInsetsPayload?
    public let paddingInsideBackground: Bool?
    /// The padding is inside the fixed-size frame (`.padding(8).frame(width: 220)`).
    public let paddingInsideFrame: Bool?
    /// Where the view sits inside a frame larger than itself: `.frame(…, alignment:)`.
    public let frameHorizontalAlignment: String?
    public let frameVerticalAlignment: String?
    public let toolbarPlacement: String?
    /// "bar" for the stack hosting a window's `.commands`, "menu" for each of its menus.
    public let commandMenuRole: String?
    /// .animation(_:value:) on this view, and its .transition (opacity, scale, slide, identity).
    public let animationName: String?
    public let transitionName: String?
    /// .draggable(payload) text, and .dropDestination (the view accepts drops).
    public let dragPayload: String?
    public let acceptsDrop: Bool?
    /// One of the items that are dragged onto each other to change their order.
    public let isMovable: Bool?
    /// "between" for a row that takes drops before and after itself, "on" for one that takes them itself.
    public let rowDrop: String?
    /// A row of a `List(selection:)`: which one, for the list's selectionChanged, and whether it is selected.
    public let listRowIndex: Int?
    public let listRowIsSelected: Bool?
    /// Whether several rows of the list can be selected.
    public let selectsSeveral: Bool?
    /// .toggleStyle / .pickerStyle / .textFieldStyle / .listStyle names (automatic, switch, checkbox,
    /// button, menu, segmented, inline, plain, roundedBorder, inset, insetGrouped, grouped, sidebar).
    public let toggleStyle: String?
    public let pickerStyle: String?
    public let textFieldStyle: String?
    public let listStyle: String?
    /// .tint: the accent color for this view's controls (and those inside it).
    public let tintHex: String?
    /// .badge(_:) text or count.
    public let badgeText: String?
    /// Image(_ name:) asset name; file and URL images use urlString.
    public let imageName: String?
    /// Image.resizable() and .aspectRatio(contentMode:) ("fit" / "fill").
    public let imageResizable: Bool?
    public let imageContentMode: String?
    public let aspectRatio: Double?
    public let aspectRatioContentMode: String?
    public let fixedSizeHorizontal: Bool?
    public let fixedSizeVertical: Bool?
    public let rotationDegrees: Double?
    public let scaleX: Double?
    public let scaleY: Double?
    public let anchorX: Double?
    public let anchorY: Double?
    public let offsetX: Double?
    public let offsetY: Double?
    public let webHTML: String?
    public let webBaseURL: String?
    public let webJavaScriptEnabled: Bool?
    public let layoutPriority: Double?
    public let ignoresSafeArea: Bool?
    public let ignoresTopSafeArea: Bool?
    public let hidesWindowToolbar: Bool?
    public let windowTabs: WindowTabsDescriptor?
    public let progressViewStyle: String?
    public let blurRadius: Double?
    public let glassEffect: Bool?
    public let columnVisibility: String?
    public let removesSidebarToggle: Bool?
    public let sidebarWidth: Double?
    public let listRowInsets: WinUIInsetsPayload?
    public let splitColumns: String?
    public let contentColumnWidth: Double?
    public let stackSizedBy: String?
    public let windowSceneID: String?
    public let matchedGeometryID: String?
    public let width: Double?
    public let height: Double?
    public let minWidth: Double?
    public let idealWidth: Double?
    public let maxWidth: Double?
    public let minHeight: Double?
    public let idealHeight: Double?
    public let maxHeight: Double?
    public let fillMaxWidth: Bool?
    public let fillMaxHeight: Bool?
    public let textAlignment: String?
    public let scrollAxes: String?
    public let scrollAnchorX: Double?
    public let scrollAnchorY: Double?
    public let scrollSizeAnchorX: Double?
    public let scrollSizeAnchorY: Double?
    public let scrollAlignmentX: Double?
    public let scrollAlignmentY: Double?
    public let fontSize: Double?
    public let fluentFontWeight: String?
    public let fluentFontFamily: String?
    public let isMonospacedDigit: Bool?
    public let isItalic: Bool?
    public let lineLimit: Int?
    public let minimumScaleFactor: Double?
    public let lineSpacing: Double?
    public let tracking: Double?
    public let labelsHidden: Bool?
    public let foregroundHex: String?
    public let backgroundHex: String?
    public let fillHex: String?
    /// LinearGradient start/end (RadialGradient: center in start) as unit points.
    public let gradientStartX: Double?
    public let gradientStartY: Double?
    public let gradientEndX: Double?
    public let gradientEndY: Double?
    /// .shadow(color:radius:x:y:)
    public let shadowHex: String?
    public let shadowRadius: Double?
    public let shadowX: Double?
    public let shadowY: Double?
    public let borderHex: String?
    public let borderWidth: Double?
    public let shapeKind: String?
    public let strokeHex: String?
    public let strokeWidth: Double?
    public let cornerRadius: Double?
    public let opacity: Double?
    public let isDisabled: Bool?
    public let isClipped: Bool?
    public let controlSize: String?
    public let isTextSelectable: Bool?
    public let isHeading: Bool?
    public let headingLevel: Int?
    public let layoutDirection: String?
    public let readsOnlyItsLabel: Bool?
    public let isFocused: Bool?
    public let tracksPresses: Bool?
    public let isSelected: Bool?
    public let navigationTitle: String?
    public let titleAlignment: String?
    public let isSearchMinimized: Bool?
    public let canGoBack: Bool?
    public let navigationDepth: Int?
    public let gridColumnCount: Int?
    public let acceleratorKey: String?
    public let acceleratorModifiers: [String]?
    public let tooltipText: String?
    public let automationName: String?
    public let accessibilityHint: String?
    public let accessibilityIdentifier: String?
    public let accessibilityValue: String?
    public let accessibilityHidden: Bool?
    /// "default", "adjustable", "named:Delete" …, in the order of `accessibilityActions`.
    public let accessibilityActions: [String]?
    public let allowsHitTesting: Bool?
    public let columnTitles: [String]?
    public let gridColumnSpecs: [String]?
    public let gridHorizontalSpacing: Double?
    /// For `table`: the sorted column and direction.
    public let sortColumnIndex: Int?
    public let sortAscending: Bool?
    /// For `table`: per shown column, its width (0 = shares the free width) and minimum width.
    public let tableColumnWidths: [Double]?
    public let tableColumnMinWidths: [Double]?
    /// For `table` with `columnCustomization:`: each customizable column as "id", "title", shown.
    public let tableColumnIDs: [String]?
    public let tableColumnTitles: [String]?
    public let tableColumnShown: [Bool]?
    /// For `table`: "single" | "multiple" selection.
    public let tableSelectionMode: String?
    /// For `table`: rows in the whole table, and the materialized window [start, end).
    public let totalRowCount: Int?
    public let visibleRowStart: Int?
    public let visibleRowEnd: Int?
    public let options: [String]?
    public let tabGlyphs: [String]?
    public let tabFluentIcons: [String]?
    public let tabViewStyle: String?
    public let tabBadges: [String]?
    public let tabSections: [String]?
    public let tabParts: [String]?
    public let prefersTabSidebar: Bool?
    public let pageDots: String?
    public let selectedIndex: Int?
    public let isPresented: Bool?
    public let alertTitle: String?
    public let alertMessage: String?
    public let gradientStops: [WinUIGradientStopPayload]?
    public let canvasCommands: [CanvasDrawCommand]?
    /// The commands' colors in the order they are used, as the other colors on the wire.
    public let canvasColors: [String]?
    public let imageDataBase64: String?
    public let imagePointWidth: Double?
    public let imagePointHeight: Double?

    public init(descriptor: WidgetDescriptor) {
        let p = descriptor.properties
        self.kind = descriptor.kind.rawValue
        self.nativeControl = WinUI3Backend.nativeControlName(for: descriptor.kind)
        self.text = p.text
        self.textRuns = p.textRuns?.map(WinUITextRunPayload.init)
        self.showsTextRuns = p.showsTextRuns ? true : nil
        self.textSelection = p.textSelection?.offsets
        self.title = p.title
        self.placeholder = p.placeholder
        self.subtitle = p.subtitle
        self.fluentGlyph = p.systemImage.map { SemanticSymbol.lookup($0).fluentGlyph }
        self.fluentIcon = p.systemImage.flatMap { SemanticSymbol.lookup($0).fluentIconSpec }
        self.isOn = p.isOn
        self.hasDoubleValue = p.doubleValue != nil ? true : nil
        self.doubleValue = p.doubleValue
        self.rangeLower = p.rangeLower
        self.rangeUpper = p.rangeUpper
        self.stepValue = p.stepValue
        self.sliderDetails = p.sliderDetails
        self.urlString = p.urlString
        self.isExpanded = p.isExpanded
        self.menuIndicatorHidden = p.menuIndicatorHidden
        self.scrollIndicatorsHidden = p.scrollIndicatorsHidden
        self.scrollDisabled = p.scrollDisabled
        self.scrollSnap = p.scrollSnap
        self.scrollSnapX = p.scrollSnapAnchor.map { Double($0.x) }
        self.scrollSnapY = p.scrollSnapAnchor.map { Double($0.y) }
        self.scrollSnapsByOne = p.scrollSnapsByOne
        self.scrollLocksAxis = p.scrollLocksAxis
        self.scrollBarFlashes = p.scrollBarFlashes
        self.isScrollTargetLayout = p.isScrollTargetLayout
        self.sectionHasHeaderView = p.sectionHasHeaderView
        self.isCollapsible = p.isCollapsible
        self.buttonRole = p.buttonRole
        self.fluentButtonStyle = WinUI3StyleRenderer.fluentButtonStyleResource(
            styleName: p.buttonStyleName,
            role: p.buttonRole
        )
        self.spacing = p.spacing
        self.horizontalAlignment = (p.horizontalAlignment ?? p.alignment?.horizontal).map(Self.wireAlignment)
        self.verticalAlignment = (p.verticalAlignment ?? p.alignment?.vertical).map(Self.wireAlignment)
        self.gestureKind = p.gestureKind
        self.fillsWhenOpened = p.fillsWhenOpened
        self.measuresIdealHeight = p.measuresIdealHeight
        self.reportsPosition = p.positionSources != nil ? true : nil
        self.lazyRows = p.lazyRows.map {
            [Int($0.group), $0.first, $0.count, $0.builtFirst, $0.builtCount, $0.builtWidgets, $0.total]
        }
        self.minLength = p.minLength.flatMap { $0.isFinite ? $0 : nil }
        self.nativeViewType = p.nativeViewType
        self.nativeViewData = p.nativeViewData
        self.padding = p.padding.map(WinUIInsetsPayload.init)
        self.paddingInsideBackground = p.paddingInsideBackground
        self.paddingInsideFrame = p.paddingInsideFrame
        self.frameHorizontalAlignment = p.frame.map { Self.wireAlignment($0.alignment.horizontal) }
        self.frameVerticalAlignment = p.frame.map { Self.wireAlignment($0.alignment.vertical) }
        self.toolbarPlacement = p.toolbarPlacement
        self.toggleStyle = p.toggleStyleName
        self.pickerStyle = p.pickerStyleName
        self.textFieldStyle = p.textFieldStyleName
        self.listStyle = p.listStyleName
        self.tintHex = p.tintColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        self.badgeText = p.badgeText
        if case .named(let name)? = p.imageSource { self.imageName = name } else { self.imageName = nil }
        self.imageResizable = p.imageSource == nil ? nil : (p.isOn ?? false)
        self.imageContentMode = p.imageContentMode
        self.animationName = p.animationName
        self.transitionName = p.transitionName
        self.dragPayload = p.dragPayload
        self.acceptsDrop = p.acceptsDrop
        self.isMovable = p.movableRow == nil ? nil : true
        self.rowDrop = p.rowDrop.map { row in MainActor.assumeIsolated { row.isBetween } ? "between" : "on" }
        self.listRowIndex = p.listRowIndex
        self.listRowIsSelected = p.listRowIsSelected
        self.selectsSeveral = p.selectedIndices == nil ? nil : true
        self.commandMenuRole = p.hostsCommandMenus == true ? "bar" : (p.isCommandMenu == true ? "menu" : nil)
        self.width = p.frame?.width.flatMap { $0.isFinite ? $0 : nil }
        self.height = p.frame?.height.flatMap { $0.isFinite ? $0 : nil }
        self.minWidth = p.frame?.minWidth.flatMap { $0.isFinite ? $0 : nil }
        self.idealWidth = p.frame?.idealWidth.flatMap { $0.isFinite ? $0 : nil }
        self.maxWidth = p.frame?.maxWidth.flatMap { $0.isFinite ? $0 : nil }
        self.minHeight = p.frame?.minHeight.flatMap { $0.isFinite ? $0 : nil }
        self.idealHeight = p.frame?.idealHeight.flatMap { $0.isFinite ? $0 : nil }
        self.maxHeight = p.frame?.maxHeight.flatMap { $0.isFinite ? $0 : nil }
        self.fillMaxWidth = p.frame?.maxWidth == .infinity ? true : nil
        self.fillMaxHeight = p.frame?.maxHeight == .infinity ? true : nil
        self.textAlignment = p.textAlignment?.rawValue
        self.scrollAnchorX = p.scrollAnchor.map { Double($0.x) }
        self.scrollAnchorY = p.scrollAnchor.map { Double($0.y) }
        self.scrollSizeAnchorX = p.scrollSizeAnchor.map { Double($0.x) }
        self.scrollSizeAnchorY = p.scrollSizeAnchor.map { Double($0.y) }
        self.scrollAlignmentX = p.scrollAlignment.map { Double($0.x) }
        self.scrollAlignmentY = p.scrollAlignment.map { Double($0.y) }
        if let axes = p.scrollAxes {
            if axes.contains(.horizontal) && axes.contains(.vertical) {
                self.scrollAxes = "both"
            } else if axes.contains(.horizontal) {
                self.scrollAxes = "horizontal"
            } else {
                self.scrollAxes = "vertical"
            }
        } else {
            self.scrollAxes = nil
        }
        self.fontSize = p.font.map { WinUI3StyleRenderer.fluentFontSize(for: $0) }
        if p.isBold == true {
            self.fluentFontWeight = "Bold"
        } else {
            self.fluentFontWeight = p.font.map { WinUI3StyleRenderer.fluentFontWeight(for: $0.fontWeight) }
        }
        self.fluentFontFamily = p.font.map { WinUI3StyleRenderer.fluentFontFamily(for: $0.design) }
        self.isMonospacedDigit = p.isMonospacedDigit
        self.isItalic = p.isItalic
        self.lineLimit = p.lineLimit
        self.minimumScaleFactor = p.minimumScaleFactor.flatMap { $0 > 0 && $0 < 1 ? $0 : nil }
        self.lineSpacing = p.lineSpacing
        self.tracking = p.tracking
        self.labelsHidden = p.labelsHidden
        self.foregroundHex = p.foregroundColor.flatMap {
            $0.semantic == .primary ? nil : WinUI3StyleRenderer.fluentColorSpec($0)
        }
        // Colors are `#AARRGGBB` or `theme:<FluentBrushKey>` (follows light/dark).
        self.backgroundHex = p.backgroundColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        self.fillHex = p.color.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        self.gradientStartX = p.gradientStart?.x
        self.gradientStartY = p.gradientStart?.y
        self.gradientEndX = p.gradientEnd?.x
        self.gradientEndY = p.gradientEnd?.y
        self.shadowHex = p.shadowRadius == nil ? nil : p.shadowColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        self.shadowRadius = p.shadowRadius
        self.shadowX = p.shadowRadius == nil ? nil : p.shadowX
        self.shadowY = p.shadowRadius == nil ? nil : p.shadowY
        self.borderHex = p.borderColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        self.borderWidth = p.borderWidth
        self.shapeKind = p.shapeKind
        self.strokeHex = p.strokeColor.map { WinUI3StyleRenderer.fluentColorSpec($0) }
        self.strokeWidth = p.strokeWidth
        self.cornerRadius = p.cornerRadius
        self.opacity = p.opacity
        self.isDisabled = p.isDisabled
        self.isClipped = p.isClipped
        self.isTextSelectable = p.isTextSelectable
        self.controlSize = p.controlSize?.rawValue
        self.isHeading = p.accessibilityTraits.map { $0.contains(.isHeader) }
        self.headingLevel = p.headingLevel
        self.layoutDirection = p.layoutDirection?.rawValue
        self.readsOnlyItsLabel = p.readsOnlyItsLabel ? true : nil
        self.isFocused = p.isFocused
        self.tracksPresses = p.tracksPresses
        self.isSelected = p.isSelected
        self.navigationTitle = p.navigationTitle
        self.titleAlignment = p.titleAlignment
        self.isSearchMinimized = p.isSearchMinimized
        self.canGoBack = p.canGoBack
        self.navigationDepth = p.navigationDepth
        self.gridColumnCount = p.gridColumnCount
        self.acceleratorKey = p.keyboardShortcut?.key
        self.acceleratorModifiers = p.keyboardShortcut.map {
            WinUI3StyleRenderer.windowsAcceleratorModifiers(from: $0.modifiers)
        }
        self.tooltipText = p.helpText
        self.automationName = p.accessibilityLabel
        self.accessibilityHint = p.accessibilityHint
        self.accessibilityIdentifier = p.accessibilityIdentifier
        self.accessibilityValue = p.accessibilityValue
        self.accessibilityHidden = p.accessibilityHidden
        self.accessibilityActions = p.accessibilityActions?.map { $0.kind == .named ? "named:\($0.name)" : $0.kind.rawValue }
        self.allowsHitTesting = p.allowsHitTesting
        self.columnTitles = p.columnTitles
        self.gridColumnSpecs = p.gridColumnSpecs
        self.gridHorizontalSpacing = p.gridHorizontalSpacing
        self.sortColumnIndex = p.sortColumnIndex
        self.sortAscending = p.sortAscending
        self.tableColumnWidths = p.tableColumnWidths
        self.tableColumnMinWidths = p.tableColumnMinWidths
        self.tableColumnIDs = p.tableColumnStates?.map(\.id)
        self.tableColumnTitles = p.tableColumnStates?.map(\.title)
        self.tableColumnShown = p.tableColumnStates?.map(\.isVisible)
        self.tableSelectionMode = p.tableSelectionMode
        self.totalRowCount = p.totalRowCount
        self.visibleRowStart = p.visibleRowStart
        self.visibleRowEnd = p.visibleRowEnd
        self.options = p.options
        self.tabGlyphs = p.tabIcons?.map { $0.isEmpty ? "" : SemanticSymbol.lookup($0).fluentGlyph }
        self.tabFluentIcons = p.tabIcons?.map { $0.isEmpty ? "" : SemanticSymbol.lookup($0).fluentIconSpec ?? "" }
        self.tabViewStyle = p.tabViewStyleName
        self.tabBadges = p.tabBadges
        self.tabSections = p.tabSections
        self.tabParts = p.tabParts
        self.prefersTabSidebar = p.prefersTabSidebar
        self.pageDots = p.pageDots
        self.selectedIndex = p.selectedIndex
        self.isPresented = p.isPresented
        self.alertTitle = p.alertTitle
        self.alertMessage = p.alertMessage
        self.gradientStops = p.gradientStops?.map(WinUIGradientStopPayload.init)
        let canvasCommands = p.canvasCommands
        self.canvasCommands = canvasCommands
        self.canvasColors = canvasCommands.map { $0.flatMap(Self.colors(of:)).map(WinUI3StyleRenderer.fluentColorSpec) }
        self.imageDataBase64 = p.imageData?.base64EncodedString()
        self.imagePointWidth = p.imagePointWidth
        self.imagePointHeight = p.imagePointHeight
        self.aspectRatio = p.aspectRatio
        self.aspectRatioContentMode = p.aspectRatioContentMode
        self.fixedSizeHorizontal = p.fixedSizeHorizontal
        self.fixedSizeVertical = p.fixedSizeVertical
        self.rotationDegrees = p.rotationDegrees
        self.scaleX = p.scaleX
        self.scaleY = p.scaleY
        self.anchorX = p.transformAnchor.map { Double($0.x) }
        self.anchorY = p.transformAnchor.map { Double($0.y) }
        self.offsetX = p.offsetX
        self.offsetY = p.offsetY
        self.webHTML = p.webHTML
        self.webBaseURL = p.webBaseURL
        self.webJavaScriptEnabled = p.webJavaScriptEnabled
        self.layoutPriority = p.layoutPriority
        self.ignoresSafeArea = p.ignoresSafeArea
        self.ignoresTopSafeArea = p.ignoresTopSafeArea
        self.hidesWindowToolbar = p.hidesWindowToolbar
        self.windowTabs = p.windowTabs
        self.progressViewStyle = p.progressViewStyleName
        self.blurRadius = p.blurRadius
        self.glassEffect = p.glassEffect
        self.columnVisibility = p.columnVisibility
        self.removesSidebarToggle = p.removesSidebarToggle
        self.sidebarWidth = p.sidebarWidth
        self.listRowInsets = p.listRowInsets.map(WinUIInsetsPayload.init)
        self.splitColumns = p.splitColumns
        self.contentColumnWidth = p.contentColumnWidth
        self.stackSizedBy = p.stackSizedBy
        self.windowSceneID = p.windowSceneID
        self.matchedGeometryID = p.matchedGeometryID
    }

    private static func colors(of command: CanvasDrawCommand) -> [ColorValue] {
        switch command {
        case .fill(_, let color), .stroke(_, let color, _, _, _), .drawText(_, _, let color, _, _, _): [color]
        case .fillLinearGradient(_, let stops, _, _), .fillRadialGradient(_, let stops, _, _, _): stops.map(\.color)
        case .paint(_, let paint, _, _): paint.stops.map(\.color)
        case .layer(let layer): (layer.effects ?? []).compactMap(\.color)
        case .styledText(let text, _, _): text.runs.flatMap { [$0.color] + ($0.background.map { [$0] } ?? []) }
        default: []
        }
    }

    static func wireAlignment(_ a: HorizontalAlignment) -> String {
        switch a.kind {
        case .leading, .listRowSeparatorLeading: "leading"
        case .center: "center"
        case .trailing, .listRowSeparatorTrailing: "trailing"
        }
    }

    static func wireAlignment(_ a: VerticalAlignment) -> String {
        switch a.kind {
        case .top, .firstTextBaseline: "top"
        case .center: "center"
        case .bottom, .lastTextBaseline: "bottom"
        }
    }
}

public struct WinUIMutationOp: Codable, Equatable, Sendable {
    public let op: String
    public let handle: UInt64?
    public let widget: WinUIWidgetPayload?
    public let children: [UInt64]?
    /// For `scrollIntoView`; absent to scroll as little as it takes.
    public var anchorX: Double?
    public var anchorY: Double?

    public init(mutation: WinUIMutation) {
        switch mutation {
        case .create(let handle, let descriptor):
            self.op = "create"
            self.handle = handle.rawValue
            self.widget = WinUIWidgetPayload(descriptor: descriptor)
            self.children = nil
        case .update(let handle, let descriptor):
            self.op = "update"
            self.handle = handle.rawValue
            self.widget = WinUIWidgetPayload(descriptor: descriptor)
            self.children = nil
        case .destroy(let handle):
            self.op = "destroy"
            self.handle = handle.rawValue
            self.widget = nil
            self.children = nil
        case .setChildren(let parent, let children):
            self.op = "setChildren"
            self.handle = parent.rawValue
            self.widget = nil
            self.children = children.map(\.rawValue)
        case .setRoot(let handle):
            self.op = "setRoot"
            self.handle = handle?.rawValue
            self.widget = nil
            self.children = nil
        case .scrollIntoView(let handle, let anchor):
            self.op = "scrollIntoView"
            self.handle = handle.rawValue
            self.widget = nil
            self.children = nil
            self.anchorX = anchor.map { Double($0.x) }
            self.anchorY = anchor.map { Double($0.y) }
        }
    }
}

public struct WinUIMutationBatch: Codable, Equatable, Sendable {
    public let abiVersion: UInt32
    public let mutations: [WinUIMutationOp]
    /// The `withAnimation` animation these mutations came from, if any (Animation.name).
    public let animationName: String?

    public init(abiVersion: UInt32 = 1, mutations: [WinUIMutationOp], animationName: String? = nil) {
        self.abiVersion = abiVersion
        self.mutations = mutations
        self.animationName = animationName
    }
}

public struct WinUIInboundEvent: Codable, Equatable, Sendable {
    public enum EventType: String, Codable, Sendable {
        case click
        case boolChanged
        case textChanged
        case doubleChanged
        case selectionChanged
        case focusChanged
        /// Items dropped on a .dropDestination view (textValues).
        case drop
        /// A drag moved over a .dropDestination view (x/y).
        case dropMoved
        /// A view with the `dragPayload` in `textValue` is about to be dragged from x/y.
        case dragBegan
        /// The drag is over (`boolValue` = something took it).
        case dragEnded
        /// A drag entered (true) or left (false) a .dropDestination view (isTargeted).
        case hoverChanged
        /// Long-press gesture triggered on a .onLongPressGesture host.
        case longPress
        /// Hardware key press event on a .onKeyPress host (`textValue` = wire key name, `intValue` = EventModifiers rawValue).
        case keyPress
        /// Pointer/touch drag gesture event (`textValue` = "changed"/"ended", startX/startY/x/y).
        case drag
        /// Pinch/scale magnification gesture event (`textValue` = "changed"/"ended", scale).
        case magnification
        /// The wheel turned over an .onScrollWheel host (deltaX/deltaY in notches, x/y).
        case scrollWheel
        /// A .onGeometryChange host was laid out (`doubleValue` = width, `heightValue` = height).
        case sizeChanged
        /// A widget with `reportsPosition` moved in its window (`x`, `y`: its top left corner).
        case positionChanged
        /// Rows of a lazily built `ForEach` came near the viewport (`intValue` ..< `endValue`).
        case rowsNeeded
        /// What is selected in a text field (`intValue` ..< `endValue`, in UTF-16 units).
        case textSelectionChanged
        /// A screen reader ran an action (`intValue` = its place in `accessibilityActions`, `boolValue` = its flag).
        case accessibilityAction
    }

    public let type: EventType
    public let handle: UInt64
    public let boolValue: Bool?
    public let textValue: String?
    public let doubleValue: Double?
    public let intValue: Int?
    public let textValues: [String]?
    public let startX: Double?
    public let startY: Double?
    public let x: Double?
    public let y: Double?
    public let scale: Double?
    public let heightValue: Double?
    public let endValue: Int?
    /// `GestureEvent.PointerButton` and `PointerInputKind` of a `drag`.
    public let button: String?
    public let pointerKind: String?
    public let deltaX: Double?
    public let deltaY: Double?

    public init(
        type: EventType,
        handle: UInt64,
        boolValue: Bool? = nil,
        textValue: String? = nil,
        doubleValue: Double? = nil,
        intValue: Int? = nil,
        textValues: [String]? = nil,
        startX: Double? = nil,
        startY: Double? = nil,
        x: Double? = nil,
        y: Double? = nil,
        scale: Double? = nil,
        heightValue: Double? = nil,
        endValue: Int? = nil,
        button: String? = nil,
        pointerKind: String? = nil,
        deltaX: Double? = nil,
        deltaY: Double? = nil
    ) {
        self.button = button
        self.pointerKind = pointerKind
        self.deltaX = deltaX
        self.deltaY = deltaY
        self.textValues = textValues
        self.heightValue = heightValue
        self.endValue = endValue
        self.type = type
        self.handle = handle
        self.boolValue = boolValue
        self.textValue = textValue
        self.doubleValue = doubleValue
        self.intValue = intValue
        self.startX = startX
        self.startY = startY
        self.x = x
        self.y = y
        self.scale = scale
    }
}
