import Foundation
import TepCore

// MARK: - Outbound Wire DTOs (Swift TepCore -> Kotlin Jetpack Compose)

public struct WireRGBA: Codable, Equatable, Sendable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double
    public let semantic: String?

    /// Returns the wire semantic token for theme-dependent colors that should follow the
    /// host's Light/Dark `MaterialTheme.colorScheme` instead of the light-theme RGB fallback.
    public static func themeSemanticName(_ semantic: ColorValue.Semantic) -> String? {
        switch semantic {
        case .primary, .secondary, .tertiary, .accent,
             .background, .secondaryBackground, .tertiaryBackground,
             .material, .separator:
            return semantic.rawValue
        default:
            return nil
        }
    }

    public init(_ color: ColorValue) {
        self.r = color.red
        self.g = color.green
        self.b = color.blue
        self.a = color.opacity
        self.semantic = Self.themeSemanticName(color.semantic)
    }
}

/// A part of a text with a style of its own; what is absent is as in the rest of the widget.
/// A press on a `link` is sent back as `textChanged` with the link.
public struct WireTextRun: Codable, Equatable, Sendable {
    public let text: String
    public let fontTextStyle: String?
    public let fontSize: Double?
    public let fontWeight: String?
    public let isItalic: Bool?
    public let isMonospaced: Bool?
    public let isSerif: Bool?
    /// Below 0 for narrow letters, as in `Font.Width`.
    public let fontWidth: Double?
    public let foreground: WireRGBA?
    public let background: WireRGBA?
    public let isUnderlined: Bool?
    public let isStruckThrough: Bool?
    public let tracking: Double?
    public let baselineOffset: Double?
    public let link: String?
    public let materialIcon: String?
    public let imageName: String?
    public let imageWidth: Double?
    public let imageHeight: Double?

    public init(_ run: TextRun) {
        imageWidth = run.imageSize?.width
        imageHeight = run.imageSize?.height
        text = run.text
        fontTextStyle = run.textStyle?.rawValue
        fontSize = run.pointSize
        fontWeight = run.weight?.rawValue
        isItalic = run.isItalic
        isMonospaced = run.isMonospaced
        isSerif = run.isSerif
        fontWidth = run.fontWidth.map { Double($0.value) }
        foreground = run.foregroundColor.map(WireRGBA.init)
        background = run.backgroundColor.map(WireRGBA.init)
        isUnderlined = run.isUnderlined
        isStruckThrough = run.isStruckThrough
        tracking = run.tracking
        baselineOffset = run.baselineOffset
        link = run.link
        switch run.image {
        case .systemSymbol(let name): (materialIcon, imageName) = (SemanticSymbol.lookup(name).materialIconName, nil)
        case .named(let name), .filePath(let name): (materialIcon, imageName) = (nil, name)
        case .url, .data, nil: (materialIcon, imageName) = (nil, nil)
        }
    }
}

public struct WireInsets: Codable, Equatable, Sendable {
    public let top: Double
    public let leading: Double
    public let bottom: Double
    public let trailing: Double

    public init(_ insets: EdgeInsets) {
        self.top = Double(insets.top)
        self.leading = Double(insets.leading)
        self.bottom = Double(insets.bottom)
        self.trailing = Double(insets.trailing)
    }
}

public struct WireGradientStop: Codable, Equatable, Sendable {
    public let color: WireRGBA
    public let location: Double

    public init(_ stop: GradientStop) {
        self.color = WireRGBA(stop.color)
        self.location = stop.location
    }
}

public struct WireWidgetPayload: Codable, Equatable, Sendable {
    public let kind: String
    public let text: String?
    public var textRuns: [WireTextRun]?
    public let title: String?
    public let placeholder: String?
    public let subtitle: String?
    public let materialIcon: String?
    public let isOn: Bool?
    public let hasDoubleValue: Bool?
    public let doubleValue: Double?
    public let rangeLower: Double?
    public let rangeUpper: Double?
    public let stepValue: Double?
    public let sliderDetails: SliderDetails?
    public let urlString: String?
    public let isExpanded: Bool?
    public let buttonRole: String?
    public let buttonStyle: String?
    public let controlSize: String?
    public let reportsPosition: Bool?
    public let sectionHasHeaderView: Bool?
    public let sectionHasFooterView: Bool?
    public let sectionPart: String?
    public let submitLabel: String?
    public let isTextSelectable: Bool?
    public let interactiveDismissDisabled: Bool?
    public let scrollDismissesKeyboard: String?
    public let scrollDisabled: Bool?
    public let textContentType: String?
    public let listRowBackground: WireRGBA?
    public let listRowInsets: WireInsets?
    public let listRowIndex: Int?
    public let listRowIsSelected: Bool?
    public let navigationBarHidden: Bool?
    public let hidesBackButton: Bool?
    public let hidesColumnHeaders: Bool?
    public let listSectionSpacing: Double?
    public let minListRowHeight: Double?
    public let alternatesRows: Bool?
    public let isBordered: Bool?
    public let hasLargeTitle: Bool?
    public let sensoryFeedback: String?
    public let minimumScaleFactor: Double?
    public let toggleStyle: String?
    public let pickerStyle: String?
    public let textFieldStyle: String?
    public let listStyle: String?
    public let tabViewStyle: String?
    public let pageDots: String?
    public let tabSections: [String]?
    public let tabParts: [String]?
    public let prefersTabSidebar: Bool?
    public let tabBarMinimizes: String?
    public let barMinimizes: String?
    public let titleAlignment: String?
    public let isSearchMinimized: Bool?
    public let gestureKind: String?
    /// Of a menu or swipe actions: tell of opening it (`boolChanged`), and its content comes.
    public let fillsWhenOpened: Bool?
    public let gestureGoesFirst: Bool?
    public let foregroundPaint: ForegroundPaint?
    public let nativeViewType: String?
    public let nativeViewData: [String: String]?
    public let spacing: Double?
    public let minLength: Double?
    public let padding: WireInsets?
    public let paddingInsideBackground: Bool?
    public let paddingInsideFrame: Bool?
    public let frameHorizontalAlignment: String?
    public let frameVerticalAlignment: String?
    public let toolbarPlacement: String?
    public let width: Double?
    public let height: Double?
    public let minWidth: Double?
    public let maxWidth: Double?
    public let minHeight: Double?
    public let maxHeight: Double?
    public let fillMaxWidth: Bool?
    public let fillMaxHeight: Bool?
    public let horizontalAlignment: String?
    public let verticalAlignment: String?
    public let alignment: String?
    public let textAlignment: String?
    public let scrollAxes: String?
    public let scrollAnchorX: Double?
    public let scrollAnchorY: Double?
    public let scrollSizeAnchorX: Double?
    public let scrollSizeAnchorY: Double?
    public let scrollAlignmentX: Double?
    public let scrollAlignmentY: Double?
    public let fontSize: Double?
    public let fontTextStyle: String?
    public let fontWeight: String?
    public let isMonospaced: Bool?
    public let isSerif: Bool?
    /// Below 0 for narrow letters, as in `Font.Width`.
    public let fontWidth: Double?
    public let isMonospacedDigit: Bool?
    public let isBold: Bool?
    public let isItalic: Bool?
    public let lineLimit: Int?
    public let lineSpacing: Double?
    public let tracking: Double?
    public let foreground: WireRGBA?
    public let background: WireRGBA?
    public let fillColor: WireRGBA?
    public let tint: WireRGBA?
    public let borderColor: WireRGBA?
    public let borderWidth: Double?
    public let shapeKind: String?
    public let strokeColor: WireRGBA?
    public let strokeWidth: Double?
    public let cornerRadius: Double?
    public let shadowColor: WireRGBA?
    public let shadowRadius: Double?
    public let shadowX: Double?
    public let shadowY: Double?
    public let opacity: Double?
    public let isDisabled: Bool?
    public let isFocused: Bool?
    public let tracksPresses: Bool?
    public let isSelected: Bool?
    public let accessibilityLabel: String?
    public let accessibilityHint: String?
    public let accessibilityValue: String?
    public let accessibilityHidden: Bool?
    public let accessibilityIdentifier: String?
    public let helpText: String?
    public let pointerStyle: String?
    public let badgeProminence: String?
    public let navigationTitle: String?
    public let canGoBack: Bool?
    public let navigationDepth: Int?
    public let gridColumnCount: Int?
    public let gridColumnSpecs: [String]?
    public let gridHorizontalSpacing: Double?
    public let columnTitles: [String]?
    public let sortColumnIndex: Int?
    public let sortAscending: Bool?
    public let tableColumnWidths: [Double?]?
    public let tableColumnMinWidths: [Double?]?
    public let tableColumnIDs: [String]?
    public let tableColumnTitles: [String]?
    public let tableColumnShown: [Bool]?
    public let tableSelectionMode: String?
    public let totalRowCount: Int?
    public let visibleRowStart: Int?
    public let visibleRowEnd: Int?
    public let options: [String]?
    public let tabIcons: [String]?
    public let tabBadges: [String]?
    public let selectedIndex: Int?
    public let isPresented: Bool?
    public let alertTitle: String?
    public let alertMessage: String?
    public let searchText: String?
    public let searchPrompt: String?
    public let badgeText: String?
    public let gradientStops: [WireGradientStop]?
    public let gradientStartX: Double?
    public let gradientStartY: Double?
    public let gradientEndX: Double?
    public let gradientEndY: Double?
    public let canvasCommands: [CanvasDrawCommand]?
    public let imageDataBase64: String?
    public let imageName: String?
    public let imageResizable: Bool?
    public let imageContentMode: String?
    public let imagePointWidth: Double?
    public let imagePointHeight: Double?
    public let imageInterpolation: String?
    public let imageResizing: ImageResizing?
    public let isTemplateImage: Bool?
    public let animationName: String?
    public let transitionName: String?
    public let dragPayload: String?
    public let acceptsDrop: Bool?
    public let isMovable: Bool?
    public let commandMenuRole: String?
    public let windowTabs: WindowTabsDescriptor?
    public let acceleratorKey: String?
    public let acceleratorModifiers: [String]?
    public let keyboardType: String?
    public let autocapitalization: String?
    public let isMultiline: Bool?
    public let rotationDegrees: Double?
    public let scaleX: Double?
    public let scaleY: Double?
    public let anchorX: Double?
    public let anchorY: Double?
    public let detentFractions: [Double]?
    public let detentHeights: [Double]?
    public let hidesSeparatorAbove: Bool?
    public let hidesSeparatorBelow: Bool?
    public let separatorTintAbove: WireRGBA?
    public let separatorTintBelow: WireRGBA?
    public let sectionIndexLabel: String?
    public let hidesSectionIndex: Bool?
    public let listRowSpacing: Double?
    public let accessibilityTraits: [String]?
    public let accessibilitySortPriority: Double?
    public let layoutDirection: String?
    public let accessibilityChildren: String?
    /// The kind of each action, or its name after "named:".
    public let accessibilityActions: [String]?
    /// Start and end in UTF-16 units; empty if the field only tells what the person selects.
    public let textSelection: [Int]?
    public let allowsHitTesting: Bool?
    public let isClipped: Bool?
    public let clipPath: [Path.Command]?
    public let colorMatrix: [Double]?
    public let imageScale: Double?
    public let blendMode: String?
    public let scrollSnap: String?
    public let scrollSnapX: Double?
    public let scrollSnapY: Double?
    public let scrollSnapsByOne: Bool?
    public let scrollBarFlashes: Int?
    public let scrollLocksAxis: Bool?
    public let isScrollTargetLayout: Bool?
    public let navigationSubtitle: String?
    public let barBackground: WireRGBA?
    public let sheetBackground: WireRGBA?
    public let sheetCornerRadius: Double?
    /// Up to which height the page behind the sheet can be used: a part of the screen if at most 1, or dp.
    public let sheetOpenThrough: Double?
    public let hidesScrollBackground: Bool?
    public let rotationX: Double?
    /// A matrix of three by three, row by row.
    public let projection: [Double]?
    public let rotationY: Double?
    public let buttonBorderShape: String?
    public let gridCellColumns: Int?
    public let gridColumnAlignment: String?
    public let gridCellAnchorX: Double?
    public let gridCellAnchorY: Double?
    public let gridCellUnsizedHorizontally: Bool?
    public let gridCellUnsizedVertically: Bool?
    public let shiftX: Double?
    public let shiftY: Double?
    public let collapses: String?
    public let autocorrectionDisabled: Bool?
    public let offsetX: Double?
    public let offsetY: Double?
    public let aspectRatio: Double?
    public let aspectRatioContentMode: String?
    public let measuresIdealHeight: Bool?
    public let fixedSizeHorizontal: Bool?
    public let fixedSizeVertical: Bool?
    public let webHTML: String?
    public let webBaseURL: String?
    public let webJavaScriptEnabled: Bool?
    public let layoutPriority: Double?
    public let ignoresSafeArea: Bool?
    public let safeAreaEdges: Int?
    public let progressViewStyle: String?
    public let blurRadius: Double?
    public let glassEffect: Bool?
    public let columnVisibility: String?
    public let compactColumn: Int?
    public let sidebarWidth: Double?
    public let stackSizedBy: String?
    public let isMask: Bool?
    public let windowSceneID: String?
    public let matchedGeometryID: String?

    /// Android has fewer kinds of vibration than SwiftUI has names.
    private static func feedbackName(_ kind: SensoryFeedback) -> String {
        switch kind {
        case .success, .stop: return "confirm"
        case .warning, .error: return "reject"
        case .selection, .increase, .decrease, .alignment, .levelChange: return "tick"
        case .start: return "light"
        case .impact(let weight, _): return weight == .heavy || weight == .rigid ? "heavy" : "light"
        }
    }

    static func feedbackName(_ event: TepHapticEvent) -> String {
        switch event {
        case .impact(let style, let intensity):
            return (style == .heavy || style == .rigid) && intensity >= 0.5 ? "heavy" : "light"
        case .notification(let kind): return kind == .success ? "confirm" : "reject"
        case .selection, .alignment, .levelChange, .generic: return "tick"
        }
    }

    public init(descriptor: WidgetDescriptor) {
        let p = descriptor.properties.values
        self.kind = descriptor.kind.rawValue
        self.text = p.text
        self.textRuns = p.textRuns?.map(WireTextRun.init)
        self.title = p.title
        self.placeholder = p.placeholder
        self.subtitle = p.subtitle
        self.materialIcon = p.systemImage.map { SemanticSymbol.lookup($0).materialIconName }
        self.isOn = p.isOn
        self.hasDoubleValue = p.doubleValue != nil ? true : nil
        self.doubleValue = p.doubleValue
        self.rangeLower = p.rangeLower
        self.rangeUpper = p.rangeUpper
        self.stepValue = p.stepValue
        self.sliderDetails = p.sliderDetails
        self.urlString = p.urlString
        self.isExpanded = p.isExpanded
        self.buttonRole = p.buttonRole
        self.buttonStyle = p.buttonStyleName
        self.minimumScaleFactor = p.minimumScaleFactor.flatMap { $0 > 0 && $0 < 1 ? $0 : nil }
        self.submitLabel = p.submitLabel?.rawValue
        self.isTextSelectable = p.isTextSelectable
        self.interactiveDismissDisabled = p.interactiveDismissDisabled
        self.scrollDismissesKeyboard = p.scrollDismissesKeyboard?.rawValue
        self.scrollDisabled = p.scrollDisabled
        self.textContentType = p.textContentType
        self.listRowBackground = p.listRowBackground.map(WireRGBA.init)
        self.listRowInsets = p.listRowInsets.map(WireInsets.init)
        self.listRowIndex = p.listRowIndex
        self.listRowIsSelected = p.listRowIsSelected
        self.navigationBarHidden = p.navigationBarHidden
        self.hidesBackButton = p.hidesBackButton
        self.hidesColumnHeaders = p.hidesColumnHeaders
        self.listSectionSpacing = p.listSectionSpacing
        self.minListRowHeight = p.minListRowHeight
        self.alternatesRows = p.alternatesRows
        self.isBordered = p.isBordered
        self.hasLargeTitle = p.hasLargeTitle
        self.sensoryFeedback = p.sensoryFeedback.map { "\(Self.feedbackName($0.kind))#\($0.number)" }
        self.sectionHasHeaderView = p.sectionHasHeaderView
        self.sectionHasFooterView = p.sectionHasFooterView
        self.sectionPart = p.sectionPart?.rawValue
        self.reportsPosition = p.positionSources != nil ? true : nil
        self.controlSize = p.controlSize?.rawValue
        self.toggleStyle = p.toggleStyleName
        self.pickerStyle = p.pickerStyleName
        self.textFieldStyle = p.textFieldStyleName
        self.listStyle = p.listStyleName
        self.tabViewStyle = p.tabViewStyleName
        self.pageDots = p.pageDots
        self.tabSections = p.tabSections
        self.tabParts = p.tabParts
        self.prefersTabSidebar = p.prefersTabSidebar
        self.tabBarMinimizes = p.tabBarMinimizes
        self.barMinimizes = p.barMinimizes
        self.titleAlignment = p.titleAlignment
        self.isSearchMinimized = p.isSearchMinimized
        self.gestureKind = p.gestureKind
        self.fillsWhenOpened = p.fillsWhenOpened
        self.gestureGoesFirst = p.gestureGoesFirst
        self.foregroundPaint = p.foregroundPaint
        self.nativeViewType = p.nativeViewType
        self.nativeViewData = p.nativeViewData
        self.spacing = p.spacing
        self.minLength = p.minLength.flatMap { $0.isFinite ? $0 : nil }
        self.padding = p.padding.map(WireInsets.init)
        self.paddingInsideBackground = p.paddingInsideBackground
        self.paddingInsideFrame = p.paddingInsideFrame
        self.frameHorizontalAlignment = p.frame.map { Self.wireAlignment($0.alignment.horizontal) }
        self.frameVerticalAlignment = p.frame.map { Self.wireAlignment($0.alignment.vertical) }
        self.toolbarPlacement = p.toolbarPlacement
        self.width = p.frame?.width.flatMap { $0.isFinite ? $0 : nil }
        self.height = p.frame?.height.flatMap { $0.isFinite ? $0 : nil }
        self.minWidth = p.frame?.minWidth.flatMap { $0.isFinite ? $0 : nil }
        self.maxWidth = p.frame?.maxWidth.flatMap { $0.isFinite ? $0 : nil }
        self.minHeight = p.frame?.minHeight.flatMap { $0.isFinite ? $0 : nil }
        self.maxHeight = p.frame?.maxHeight.flatMap { $0.isFinite ? $0 : nil }
        self.fillMaxWidth = p.frame?.maxWidth == .infinity ? true : nil
        self.fillMaxHeight = p.frame?.maxHeight == .infinity ? true : nil
        self.horizontalAlignment = p.horizontalAlignment?.rawValue
        self.verticalAlignment = p.verticalAlignment?.rawValue
        self.alignment = p.alignment.map { "\($0.vertical.rawValue)_\($0.horizontal.rawValue)" }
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
        self.fontSize = p.font?.pointSize
        self.fontTextStyle = p.font?.style?.rawValue
        self.fontWeight = p.font?.fontWeight.rawValue
        self.isMonospaced = p.font.map { $0.design == .monospaced }
        self.isSerif = p.font?.design == .serif ? true : nil
        self.fontWidth = p.font?.fontWidth.map { Double($0.value) }
        self.isMonospacedDigit = p.isMonospacedDigit
        self.isBold = p.isBold
        self.isItalic = (p.isItalic == true || p.font?.isItalic == true) ? true : nil
        self.lineLimit = p.lineLimit
        self.lineSpacing = p.lineSpacing
        self.tracking = p.tracking
        self.foreground = p.foregroundColor.flatMap {
            ($0.semantic == .primary && $0.opacity >= 0.999) ? nil : WireRGBA($0)
        }
        self.background = p.backgroundColor.map(WireRGBA.init)
        self.fillColor = p.color.map(WireRGBA.init)
        self.tint = p.tintColor.map(WireRGBA.init)
        self.borderColor = p.borderColor.map(WireRGBA.init)
        self.borderWidth = p.borderWidth
        self.shapeKind = p.shapeKind
        self.strokeColor = p.strokeColor.map(WireRGBA.init)
        self.strokeWidth = p.strokeWidth
        self.cornerRadius = p.cornerRadius
        self.shadowColor = p.shadowColor.map(WireRGBA.init)
        self.shadowRadius = p.shadowRadius
        self.shadowX = p.shadowX
        self.shadowY = p.shadowY
        self.opacity = p.opacity
        self.isDisabled = p.isDisabled
        self.isFocused = p.isFocused
        self.tracksPresses = p.tracksPresses
        self.isSelected = p.isSelected
        self.accessibilityLabel = p.accessibilityLabel
        self.accessibilityHint = p.accessibilityHint
        self.accessibilityValue = p.accessibilityValue
        self.accessibilityHidden = p.accessibilityHidden
        self.accessibilityIdentifier = p.accessibilityIdentifier
        self.helpText = p.helpText
        self.pointerStyle = p.pointerStyle
        self.badgeProminence = p.badgeProminence
        self.navigationTitle = p.navigationTitle
        self.canGoBack = p.canGoBack
        self.navigationDepth = p.navigationDepth
        self.gridColumnCount = p.gridColumnCount
        self.gridColumnSpecs = p.gridColumnSpecs
        self.gridHorizontalSpacing = p.gridHorizontalSpacing
        self.columnTitles = p.columnTitles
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
        self.tabIcons = p.tabIcons?.map { $0.isEmpty ? "" : SemanticSymbol.lookup($0).materialIconName }
        self.tabBadges = p.tabBadges
        self.selectedIndex = p.selectedIndex
        self.isPresented = p.isPresented
        self.alertTitle = p.alertTitle
        self.alertMessage = p.alertMessage
        self.searchText = p.searchText
        self.searchPrompt = p.searchPrompt
        self.badgeText = p.badgeText
        self.gradientStops = p.gradientStops?.map(WireGradientStop.init)
        self.gradientStartX = p.gradientStart?.x
        self.gradientStartY = p.gradientStart?.y
        self.gradientEndX = p.gradientEnd?.x
        self.gradientEndY = p.gradientEnd?.y
        self.canvasCommands = p.canvasCommands
        self.imageDataBase64 = p.imageData?.base64EncodedString()
        switch p.imageSource {
        case .named(let name): self.imageName = name
        case .filePath(let path): self.imageName = path
        default: self.imageName = nil
        }
        self.imageResizable = p.imageSource == nil ? nil : (p.isOn ?? false)
        self.imageContentMode = p.imageContentMode
        self.imagePointWidth = p.imagePointWidth
        self.imagePointHeight = p.imagePointHeight
        self.imageInterpolation = p.imageInterpolation
        self.imageResizing = p.imageResizing
        self.isTemplateImage = p.isTemplateImage
        self.animationName = p.animationName
        self.transitionName = p.transitionName
        self.dragPayload = p.dragPayload
        self.acceptsDrop = p.acceptsDrop
        self.isMovable = p.movableRow == nil && p.rowDrop == nil ? nil : true
        self.commandMenuRole = p.hostsCommandMenus == true ? "bar" : (p.isCommandMenu == true ? "menu" : nil)
        self.windowTabs = p.windowTabs
        self.acceleratorKey = p.keyboardShortcut?.key
        self.acceleratorModifiers = p.keyboardShortcut.map {
            Self.androidAcceleratorModifiers(from: $0.modifiers)
        }
        self.keyboardType = p.keyboardType
        self.autocapitalization = p.autocapitalization
        self.isMultiline = p.isMultiline
        self.rotationDegrees = p.rotationDegrees
        self.scaleX = p.scaleX
        self.scaleY = p.scaleY
        self.anchorX = p.transformAnchor.map { Double($0.x) }
        self.anchorY = p.transformAnchor.map { Double($0.y) }
        self.detentFractions = p.presentationDetents.map { $0.compactMap(\.screenFraction).sorted() }
        self.detentHeights = p.presentationDetents.map { $0.compactMap(\.fixedHeight).sorted() }
        self.hidesSeparatorAbove = p.hidesSeparatorAbove
        self.hidesSeparatorBelow = p.hidesSeparatorBelow
        self.separatorTintAbove = p.separatorTintAbove.map(WireRGBA.init)
        self.separatorTintBelow = p.separatorTintBelow.map(WireRGBA.init)
        self.sectionIndexLabel = p.sectionIndexLabel
        self.hidesSectionIndex = p.hidesSectionIndex
        self.listRowSpacing = p.listRowSpacing
        self.accessibilitySortPriority = p.accessibilitySortPriority
        self.layoutDirection = p.layoutDirection?.rawValue
        self.accessibilityTraits = p.accessibilityTraits.map { traits in
            [("header", .isHeader), ("button", .isButton), ("image", .isImage), ("selected", .isSelected)]
                .filter { (_, trait: AccessibilityTraits) in traits.contains(trait) }.map(\.0)
        }
        self.textSelection = p.textSelection?.offsets
        self.accessibilityActions = p.accessibilityActions?.map { $0.kind == .named || $0.kind == .focus ? "\($0.kind.rawValue):\($0.name)" : $0.kind.rawValue }
        self.accessibilityChildren = p.accessibilityChildren?.rawValue
        self.allowsHitTesting = p.allowsHitTesting
        self.isClipped = p.isClipped
        self.clipPath = p.clipPath
        self.colorMatrix = p.colorEffects.map(_ColorEffect.matrix(of:))
        self.imageScale = p.imageScale
        self.blendMode = p.blendMode
        self.scrollSnap = p.scrollSnap
        self.scrollSnapX = p.scrollSnapAnchor.map { Double($0.x) }
        self.scrollSnapY = p.scrollSnapAnchor.map { Double($0.y) }
        self.scrollSnapsByOne = p.scrollSnapsByOne
        self.scrollBarFlashes = p.scrollBarFlashes
        self.scrollLocksAxis = p.scrollLocksAxis
        self.isScrollTargetLayout = p.isScrollTargetLayout
        self.navigationSubtitle = p.navigationSubtitle
        self.barBackground = p.barBackground.map(WireRGBA.init)
        self.sheetBackground = p.sheetBackground.map(WireRGBA.init)
        self.sheetCornerRadius = p.sheetCornerRadius
        self.sheetOpenThrough = switch p.sheetInteraction {
        case .some(.enabled): 1e6
        case let interaction?: interaction.detent.flatMap { $0.screenFraction ?? $0.fixedHeight }
        case nil: nil
        }
        self.hidesScrollBackground = p.hidesScrollBackground
        self.rotationX = p.rotationX
        self.projection = p.projection?.parts
        self.rotationY = p.rotationY
        self.buttonBorderShape = p.buttonBorderShape
        self.gridCellColumns = p.gridCellColumns
        self.gridColumnAlignment = p.gridColumnAlignment?.rawValue
        self.gridCellAnchorX = p.gridCellAnchor?.x
        self.gridCellAnchorY = p.gridCellAnchor?.y
        self.gridCellUnsizedHorizontally = p.gridCellUnsizedAxes?.contains(.horizontal) == true ? true : nil
        self.gridCellUnsizedVertically = p.gridCellUnsizedAxes?.contains(.vertical) == true ? true : nil
        self.shiftX = p.shiftX
        self.shiftY = p.shiftY
        self.collapses = p.collapses
        self.autocorrectionDisabled = p.autocorrectionDisabled
        self.offsetX = p.offsetX
        self.offsetY = p.offsetY
        self.aspectRatio = p.aspectRatio
        self.aspectRatioContentMode = p.aspectRatioContentMode
        self.measuresIdealHeight = p.measuresIdealHeight
        self.fixedSizeHorizontal = p.fixedSizeHorizontal
        self.fixedSizeVertical = p.fixedSizeVertical
        self.webHTML = p.webHTML
        self.webBaseURL = p.webBaseURL
        self.webJavaScriptEnabled = p.webJavaScriptEnabled
        self.layoutPriority = p.layoutPriority
        self.ignoresSafeArea = p.ignoresSafeArea
        self.safeAreaEdges = p.safeAreaEdges
        self.progressViewStyle = p.progressViewStyleName
        self.blurRadius = p.blurRadius
        self.glassEffect = p.glassEffect
        self.columnVisibility = p.columnVisibility
        self.compactColumn = p.compactColumn
        self.sidebarWidth = p.sidebarWidth
        self.stackSizedBy = p.stackSizedBy
        self.isMask = p.isMask
        self.windowSceneID = p.windowSceneID
        self.matchedGeometryID = p.matchedGeometryID
    }

    static func androidAcceleratorModifiers(from modifiers: EventModifiers) -> [String] {
        var result: [String] = []
        if modifiers.contains(.command) || modifiers.contains(.control) {
            result.append("Ctrl")
        }
        if modifiers.contains(.shift) {
            result.append("Shift")
        }
        if modifiers.contains(.option) {
            result.append("Alt")
        }
        return result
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

/// What is under the finger during a drag.
public struct WireDragPicture: Codable, Equatable, Sendable {
    /// A PNG in base 64.
    public let image: String
    /// In points.
    public let width: Double
    public let height: Double

    init?(_ picture: _ViewPicture, scale: Double) {
        guard let png = TepRasterImageEncoder.encodePNG(rgba: picture.rgba, width: picture.width, height: picture.height) else { return nil }
        image = png.base64EncodedString()
        width = Double(picture.width) / scale
        height = Double(picture.height) / scale
    }
}

public struct WireMutationOp: Codable, Equatable, Sendable {
    public let op: String
    public let handle: UInt64?
    public let widget: WireWidgetPayload?
    public let children: [UInt64]?
    /// For `scrollIntoView`; absent to scroll as little as it takes.
    public var anchorX: Double?
    public var anchorY: Double?
    /// For `openURL`, `copyText`, `shareText`, `sceneState`, and `openWindow` (scene ID).
    public var text: String?
    /// Optional extra payload for `openWindow`.
    public var payload: String?
    /// For `setFullscreen`, and whether `openWindow` opens another one.
    public var boolValue: Bool?
    /// For `requestFiles`.
    public var files: WireFileRequest?
    public var sound: WireSound?
    /// For `dragBegins`; absent for a picture of the view itself.
    public var dragPicture: WireDragPicture?

    public init(mutation: ComposeMutation) {
        switch mutation {
        case .create(let handle, let descriptor):
            self.op = "create"
            self.handle = handle.rawValue
            self.widget = WireWidgetPayload(descriptor: descriptor)
            self.children = nil
        case .update(let handle, let descriptor):
            self.op = "update"
            self.handle = handle.rawValue
            self.widget = WireWidgetPayload(descriptor: descriptor)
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
        case .openURL(let text), .shareText(let text), .sceneState(let text):
            self.op = switch mutation {
            case .openURL: "openURL"
            case .shareText: "shareText"
            default: "sceneState"
            }
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = text
        case .copyText(let text, let imageFile):
            self.op = "copyText"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = text
            self.payload = imageFile
        case .copyLocalText(let text):
            self.op = "copyLocalText"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = text
        case .expireClipboard(let milliseconds):
            self.op = "expireClipboard"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = String(milliseconds)
        case .keyHandled:
            self.op = "keyHandled"
            self.handle = nil
            self.widget = nil
            self.children = nil
        case .dragBegins(let text, let picture):
            self.dragPicture = picture
            self.op = "dragBegins"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = text
        case .requestFiles(let request):
            self.op = "requestFiles"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.files = request
        case .openWindow(let sceneID, let payload, let isNew):
            self.op = "openWindow"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = sceneID
            self.payload = payload
            self.boolValue = isNew ? true : nil
        case .sound(let request):
            self.op = "sound"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.sound = WireSound(request)
        case .haptic(let kind):
            self.op = "haptic"
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.text = kind
        case .finish, .present:
            self.op = if case .finish = mutation { "finish" } else { "present" }
            self.handle = nil
            self.widget = nil
            self.children = nil
        case .setFullscreen(let enabled), .keepScreenOn(let enabled):
            self.op = if case .keepScreenOn = mutation { "keepScreenOn" } else { "setFullscreen" }
            self.handle = nil
            self.widget = nil
            self.children = nil
            self.boolValue = enabled
        }
    }
}

public struct WireMutationBatch: Codable, Equatable, Sendable {
    public let abiVersion: UInt32
    public let mutations: [WireMutationOp]
    public let animationName: String?
    /// Whether something moves, so that the host should send a `frame` for each frame of the display.
    public let wantsFrames: Bool?

    public init(abiVersion: UInt32 = 1, mutations: [WireMutationOp], animationName: String? = nil, wantsFrames: Bool? = nil) {
        self.abiVersion = abiVersion
        self.mutations = mutations
        self.animationName = animationName
        self.wantsFrames = wantsFrames
    }
}

// MARK: - Inbound Wire Events (Kotlin Jetpack Compose -> Swift TepCore)

public struct WireInboundEvent: Codable, Equatable, Sendable {
    public enum EventType: String, Codable, Sendable {
        case click
        case boolChanged
        case textChanged
        case doubleChanged
        case selectionChanged
        case focusChanged
        case frame
        case drop
        /// Something is dragged over a view that takes drops, to `x` and `y`.
        case dropMoved
        /// The view with the payload in `textValue` is about to be dragged.
        case dragBegan
        /// The drag is over; `boolValue` if something took it.
        case dragEnded
        case hoverChanged
        case longPress
        /// `textValue` is the key, `textValues` what it types, `intValue` the modifiers and `x` the `KeyPressPhases`.
        case keyPress
        /// The modifier keys that are held now are others: `intValue`.
        case modifierKeys
        case drag
        case magnification
        case scrollWheel
        case sizeChanged
        case positionChanged
        case accessibilityAction
        /// Text was selected, or the cursor moved: from `intValue` to `x`, in UTF-16 units.
        case textSelectionChanged
        /// The answer to the `requestFiles` whose id is in `handle`: `files`, an error in
        /// `textValue`, or neither when the person cancelled.
        case filesChosen
        /// The sound whose id is in `handle` is over; `boolValue`: it could be played.
        case soundFinished
        /// Foldable display hinge update (`textValue` = posture, `startX` = hingeStartDp, `x` = hingeEndDp).
        case foldingFeature
        /// The angle of the device's hinge in degrees, in `doubleValue`.
        case hinge
        /// Whether the window is the one that people work in, in `boolValue`.
        case windowActive
    }

    public let type: EventType
    public let handle: UInt64
    public let boolValue: Bool?
    public let textValue: String?
    public let doubleValue: Double?
    public let heightValue: Double?
    public let intValue: Int?
    public let textValues: [String]?
    public let startX: Double?
    public let startY: Double?
    public let x: Double?
    public let y: Double?
    public let scale: Double?
    public let rotation: Double?
    public let button: String?
    public let pointerKind: String?
    public let deltaX: Double?
    public let deltaY: Double?
    public var files: [WireChosenFile]?

    public init(
        type: EventType,
        handle: UInt64,
        boolValue: Bool? = nil,
        textValue: String? = nil,
        doubleValue: Double? = nil,
        heightValue: Double? = nil,
        intValue: Int? = nil,
        textValues: [String]? = nil,
        startX: Double? = nil,
        startY: Double? = nil,
        x: Double? = nil,
        y: Double? = nil,
        scale: Double? = nil,
        rotation: Double? = nil,
        button: String? = nil,
        pointerKind: String? = nil,
        deltaX: Double? = nil,
        deltaY: Double? = nil
    ) {
        self.type = type
        self.handle = handle
        self.boolValue = boolValue
        self.textValue = textValue
        self.doubleValue = doubleValue
        self.heightValue = heightValue
        self.intValue = intValue
        self.textValues = textValues
        self.startX = startX
        self.startY = startY
        self.x = x
        self.y = y
        self.scale = scale
        self.rotation = rotation
        self.button = button
        self.pointerKind = pointerKind
        self.deltaX = deltaX
        self.deltaY = deltaY
    }
}

// MARK: - ComposeBackend Wire Encoding & Event Decoding Extensions

public extension ComposeBackend {
    /// Drains pending mutations and serializes them into a compact UTF-8 JSON batch
    /// for single-hop JNI transfer to Kotlin's `TepStore.applyMutationBatchJson`.
    func drainEncodedBatchJSON() throws -> Data {
        let batch = WireMutationBatch(
            abiVersion: TepAndroidABI.version,
            mutations: drainMutationBatch().map(WireMutationOp.init),
            animationName: TepAnimationContext.shared.takePendingBatchAnimation()?.name,
            wantsFrames: showFrame == nil ? nil : true
        )
        return try WireJSON.encode(batch)
    }

    /// Decodes one inbound JSON UI event or a JSON array of events from Kotlin Compose and
    /// dispatches them in order, coalescing reconciliation flushes across the entire batch.
    func applyInboundEventJSON(_ data: Data) throws {
        try withDeferredFlushes {
            if data.first(where: { $0 != 0x20 && $0 != 0x09 && $0 != 0x0A && $0 != 0x0D }) == UInt8(ascii: "[") {
                for event in try JSONDecoder().decode([WireInboundEvent].self, from: data) {
                    applyInboundEvent(event)
                }
            } else {
                applyInboundEvent(try JSONDecoder().decode(WireInboundEvent.self, from: data))
            }
        }
    }

    private func applyInboundEvent(_ event: WireInboundEvent) {
        let handle = WidgetHandle(rawValue: event.handle)
        if let x = event.x, let y = event.y { eventLocation = CGPoint(x: x, y: y) }
        defer { eventLocation = nil }
        switch event.type {
        case .filesChosen:
            fileDialogs?.answer(event.handle, files: event.files, error: event.textValue)
        case .soundFinished:
            TepPlatformSounds.finished(event.handle, isWhole: event.boolValue ?? true)
        case .click:
            dispatchClick(handle: handle)
        case .boolChanged:
            if let value = event.boolValue {
                dispatchBoolChange(handle: handle, isOn: value)
            }
        case .textChanged:
            if let value = event.textValue {
                dispatchTextChange(handle: handle, text: value)
            }
        case .doubleChanged:
            if let value = event.doubleValue {
                dispatchDoubleChange(handle: handle, value: value)
            }
        case .selectionChanged:
            if let value = event.intValue {
                dispatchSelectionChange(handle: handle, index: value)
            }
        case .focusChanged:
            if let value = event.boolValue {
                dispatchFocusChange(handle: handle, isFocused: value)
            }
        case .drop:
            dispatchDrop(handle: handle, items: event.textValues ?? [])
        case .dropMoved:
            let x = event.x ?? 0, y = event.y ?? 0
            dispatchGestureEvent(handle: handle, event: GestureEvent(kind: .drop, phase: .changed, startX: x, startY: y, x: x, y: y))
        case .dragBegan:
            dispatchDragBegan(payload: event.textValue ?? "", at: CGPoint(x: event.x ?? 0, y: event.y ?? 0))
        case .dragEnded:
            _DragCenter.ended(accepted: event.boolValue ?? false)
        case .hoverChanged:
            if let value = event.boolValue {
                dispatchHoverChange(handle: handle, isHovering: value)
            }
        case .textSelectionChanged:
            if let start = event.intValue, let end = event.x.map({ Int($0) }), start >= 0, end >= start {
                dispatchTextSelectionChange(handle: handle, range: start..<end)
            }
        case .longPress:
            dispatchLongPress(handle: handle)
        case .modifierKeys:
            _HeldModifierKeys.shared.keys = EventModifiers(rawValue: event.intValue ?? 0)
        case .keyPress:
            if let keyName = event.textValue,
               let key = KeyEquivalent.fromWireName(keyName) {
                let modifiers = EventModifiers(rawValue: event.intValue ?? 0)
                dispatchKeyPress(
                    handle: handle,
                    event: KeyPressEvent(
                        key: key, characters: event.textValues?.first ?? String(key.character), modifiers: modifiers,
                        phase: event.x.map { KeyPressPhases(rawValue: Int($0)) } ?? .down)
                )
            }
        case .drag:
            let phase: GestureEvent.Phase = event.textValue.flatMap(GestureEvent.Phase.init(rawValue:)) ?? .changed
            let button = event.button.flatMap(GestureEvent.PointerButton.init(rawValue:)) ?? .primary
            let pointerKind = event.pointerKind.flatMap(GestureEvent.PointerInputKind.init(rawValue:)) ?? .touch
            dispatchGestureEvent(
                handle: handle,
                event: GestureEvent(
                    kind: .drag,
                    phase: phase,
                    startX: event.startX ?? 0,
                    startY: event.startY ?? 0,
                    x: event.x ?? 0,
                    y: event.y ?? 0,
                    button: button,
                    pointerKind: pointerKind
                )
            )
        case .scrollWheel:
            dispatchGestureEvent(
                handle: handle,
                event: GestureEvent(
                    kind: .scrollWheel,
                    phase: .changed,
                    x: event.x ?? 0,
                    y: event.y ?? 0,
                    pointerKind: .mouse,
                    deltaX: event.deltaX ?? 0,
                    deltaY: event.deltaY ?? 0
                )
            )
        case .magnification:
            let phase: GestureEvent.Phase = event.textValue.flatMap(GestureEvent.Phase.init(rawValue:)) ?? .changed
            dispatchGestureEvent(
                handle: handle,
                event: GestureEvent(
                    kind: .magnification,
                    phase: phase,
                    startX: event.startX ?? 0,
                    startY: event.startY ?? 0,
                    scale: event.scale ?? event.doubleValue ?? 1.0,
                    rotation: event.rotation ?? 0
                )
            )
        case .accessibilityAction:
            if let index = event.intValue {
                dispatchAccessibilityAction(handle: handle, index: index, increments: event.boolValue ?? false)
            }
        case .frame:
            showFrame?()
        case .positionChanged:
            if let x = event.x, let y = event.y { dispatchPositionChange(handle: handle, origin: CGPoint(x: x, y: y)) }
        case .sizeChanged:
            if let width = event.doubleValue, let height = event.heightValue {
                dispatchGeometryChange(handle: handle, size: CGSize(width: width, height: height))
            }
        case .windowActive:
            onWindowActive?(event.boolValue ?? true)
        case .hinge:
            _Hinge.isAt(degrees: event.doubleValue)
        case .foldingFeature:
            let posture = event.textValue.flatMap(TepFoldPosture.init(rawValue:)) ?? .flat
            dispatchFoldingFeature(
                TepFoldingFeature(
                    posture: posture,
                    hingeStart: event.startX ?? 0,
                    hingeEnd: event.x ?? 0
                )
            )
        }
    }
}
