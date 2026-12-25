import Foundation
#if os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit)
import AppKit
#endif
#if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
import UIKit
#endif

// Platform representable & native image/color compatibility shims for Apple SDKs and
// cross-platform Tier-1 UIKit/AppKit shims (`NSViewRepresentable`, `NSViewControllerRepresentable`,
// `UIViewRepresentable`, `UIViewControllerRepresentable`).
//
// Works on Apple SDKs (backed by real AppKit/UIKit) AND on Linux/Windows/Android
// (backed by TepCore's Tier-1 `UIView`/`UIViewController`/`UIWindow`/`UISplitViewController`
// and `NSView`/`NSViewController`/`NSWindow`/`NSSplitViewController` shims).

extension Reconciler {
    func reconcilePlatformRepresentableIfApplicable<V: View>(
        view: V,
        into node: ViewNode,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) -> Bool {
        guard view is any NSViewRepresentable || view is any NSViewControllerRepresentable
            || view is any UIViewRepresentable || view is any UIViewControllerRepresentable else { return false }
        installDynamicProperties(of: view, into: node, environment: environment)
        if let nsViewRep = view as? any NSViewRepresentable {
            nsViewRep._reconcileNSViewRepresentable(
                into: node,
                reconciler: self,
                environment: environment,
                modifiers: modifiers
            )
            return true
        }
        if let nsVCRep = view as? any NSViewControllerRepresentable {
            nsVCRep._reconcileNSViewControllerRepresentable(
                into: node,
                reconciler: self,
                environment: environment,
                modifiers: modifiers
            )
            return true
        }
        if let uiViewRep = view as? any UIViewRepresentable {
            uiViewRep._reconcileUIViewRepresentable(
                into: node,
                reconciler: self,
                environment: environment,
                modifiers: modifiers
            )
            return true
        }
        if let uiVCRep = view as? any UIViewControllerRepresentable {
            uiVCRep._reconcileUIViewControllerRepresentable(
                into: node,
                reconciler: self,
                environment: environment,
                modifiers: modifiers
            )
            return true
        }
        return false
    }
}

/// Where a representable's node keeps its native view; those from 0 are for its `@State` and the like.
private let _representableSlot = -1

@MainActor
public struct NSViewRepresentableContext<Representable: NSViewRepresentable> {
    public let coordinator: Representable.Coordinator
    public var transaction: Transaction
    public let environment: EnvironmentValues

    public init(
        coordinator: Representable.Coordinator,
        environment: EnvironmentValues,
        transaction: Transaction = Transaction()
    ) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
    }
}

@MainActor @preconcurrency
public protocol NSViewRepresentable: View where Body == Never {
    associatedtype NSViewType: NSView
    associatedtype Coordinator = Void

    typealias Context = NSViewRepresentableContext<Self>

    func makeNSView(context: Context) -> NSViewType
    func updateNSView(_ nsView: NSViewType, context: Context)
    static func dismantleNSView(_ nsView: NSViewType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSViewType, context: Context) -> CGSize?
}

public extension NSViewRepresentable where Coordinator == Void {
    func makeCoordinator() -> Void { () }
}

public extension NSViewRepresentable {
    var body: Never { fatalError("NSViewRepresentable.body should never be called") }

    static func dismantleNSView(_ nsView: NSViewType, coordinator: Coordinator) {
        _ = (nsView, coordinator)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSViewType, context: Context) -> CGSize? {
        _ = (proposal, nsView, context)
        return nil
    }
}

@MainActor
private final class NSViewRepresentableStorage<R: NSViewRepresentable> {
    let coordinator: R.Coordinator
    let nsView: R.NSViewType

    init(coordinator: R.Coordinator, nsView: R.NSViewType) {
        self.coordinator = coordinator
        self.nsView = nsView
    }
}

extension NSViewRepresentable {
    @MainActor
    func _reconcileNSViewRepresentable(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = String(describing: Self.self)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props)
        )

        let storage: NSViewRepresentableStorage<Self>
        if let existing = node.stateBackings[_representableSlot] as? NSViewRepresentableStorage<Self> {
            storage = existing
        } else {
            let coordinator = makeCoordinator()
            let context = NSViewRepresentableContext<Self>(
                coordinator: coordinator,
                environment: environment
            )
            let nsView = makeNSView(context: context)
            #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
            if nsView.window == nil {
                nsView.window = NSWindow.primary
            }
            #endif
            storage = NSViewRepresentableStorage(coordinator: coordinator, nsView: nsView)
            node.stateBackings[_representableSlot] = storage
            node.cleanupActions.append { [storage] in
                Self.dismantleNSView(storage.nsView, coordinator: storage.coordinator)
            }
        }

        let context = NSViewRepresentableContext<Self>(
            coordinator: storage.coordinator,
            environment: environment
        )
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        _contentHosts(in: storage.nsView).forEach { $0.contentChanged = nil }
        #endif
        updateNSView(storage.nsView, context: context)
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        _showHostedViews(_contentHosts(in: storage.nsView), on: node, reconciler: reconciler, environment: environment)
        #endif
    }
}

@MainActor
public struct NSViewControllerRepresentableContext<Representable: NSViewControllerRepresentable> {
    public let coordinator: Representable.Coordinator
    public var transaction: Transaction
    public let environment: EnvironmentValues

    public init(
        coordinator: Representable.Coordinator,
        environment: EnvironmentValues,
        transaction: Transaction = Transaction()
    ) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
    }
}

@MainActor @preconcurrency
public protocol NSViewControllerRepresentable: View where Body == Never {
    associatedtype NSViewControllerType: NSViewController
    associatedtype Coordinator = Void

    typealias Context = NSViewControllerRepresentableContext<Self>

    func makeNSViewController(context: Context) -> NSViewControllerType
    func updateNSViewController(_ nsViewController: NSViewControllerType, context: Context)
    static func dismantleNSViewController(_ nsViewController: NSViewControllerType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        nsViewController: NSViewControllerType,
        context: Context
    ) -> CGSize?
}

public extension NSViewControllerRepresentable where Coordinator == Void {
    func makeCoordinator() -> Void { () }
}

public extension NSViewControllerRepresentable {
    var body: Never { fatalError("NSViewControllerRepresentable.body should never be called") }

    static func dismantleNSViewController(_ nsViewController: NSViewControllerType, coordinator: Coordinator) {
        _ = (nsViewController, coordinator)
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        nsViewController: NSViewControllerType,
        context: Context
    ) -> CGSize? {
        _ = (proposal, nsViewController, context)
        return nil
    }
}

@MainActor
private final class NSViewControllerRepresentableStorage<R: NSViewControllerRepresentable> {
    let coordinator: R.Coordinator
    let controller: R.NSViewControllerType

    init(coordinator: R.Coordinator, controller: R.NSViewControllerType) {
        self.coordinator = coordinator
        self.controller = controller
    }
}

extension NSViewControllerRepresentable {
    @MainActor
    func _reconcileNSViewControllerRepresentable(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = String(describing: Self.self)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props)
        )

        let storage: NSViewControllerRepresentableStorage<Self>
        if let existing = node.stateBackings[_representableSlot] as? NSViewControllerRepresentableStorage<Self> {
            storage = existing
        } else {
            let coordinator = makeCoordinator()
            let context = NSViewControllerRepresentableContext<Self>(
                coordinator: coordinator,
                environment: environment
            )
            let controller = makeNSViewController(context: context)
            #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
            if controller.view.window == nil {
                controller.view.window = NSWindow.primary
            }
            #endif
            storage = NSViewControllerRepresentableStorage(coordinator: coordinator, controller: controller)
            node.stateBackings[_representableSlot] = storage
            node.cleanupActions.append { [storage] in
                Self.dismantleNSViewController(storage.controller, coordinator: storage.coordinator)
            }
        }

        let context = NSViewControllerRepresentableContext<Self>(
            coordinator: storage.coordinator,
            environment: environment
        )
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        _contentHosts(in: storage.controller.view).forEach { $0.contentChanged = nil }
        #endif
        updateNSViewController(storage.controller, context: context)
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        _showHostedViews(_contentHosts(in: storage.controller.view), on: node, reconciler: reconciler, environment: environment)
        #endif
    }
}

#if os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit)
public extension Image {
    nonisolated init(nsImage: NSImage) {
        if let tiff = nsImage.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            self.init(data: png)
        } else {
            self.init(data: Data())
        }
    }
}

public extension Color {
    nonisolated init(nsColor: NSColor) {
        if let srgb = nsColor.usingColorSpace(.sRGB) {
            self.init(
                red: Double(srgb.redComponent),
                green: Double(srgb.greenComponent),
                blue: Double(srgb.blueComponent),
                opacity: Double(srgb.alphaComponent)
            )
        } else {
            self.init(.primary)
        }
    }

    @_disfavoredOverload
    nonisolated init(_ nsColor: NSColor) {
        self.init(nsColor: nsColor)
    }
}

public extension NSColor {
    convenience init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        self.init(
            srgbRed: CGFloat(resolved.red),
            green: CGFloat(resolved.green),
            blue: CGFloat(resolved.blue),
            alpha: CGFloat(resolved.opacity)
        )
    }
}
#endif

@MainActor
public struct UIViewRepresentableContext<Representable: UIViewRepresentable> {
    public let coordinator: Representable.Coordinator
    public var transaction: Transaction
    public let environment: EnvironmentValues

    public init(
        coordinator: Representable.Coordinator,
        environment: EnvironmentValues,
        transaction: Transaction = Transaction()
    ) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
    }
}

@MainActor @preconcurrency
public protocol UIViewRepresentable: View where Body == Never {
    associatedtype UIViewType: UIView
    associatedtype Coordinator = Void

    typealias Context = UIViewRepresentableContext<Self>

    func makeUIView(context: Context) -> UIViewType
    func updateUIView(_ uiView: UIViewType, context: Context)
    static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIViewType, context: Context) -> CGSize?
}

public extension UIViewRepresentable where Coordinator == Void {
    func makeCoordinator() -> Void { () }
}

public extension UIViewRepresentable {
    var body: Never { fatalError("UIViewRepresentable.body should never be called") }

    static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator) {
        _ = (uiView, coordinator)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIViewType, context: Context) -> CGSize? {
        _ = (proposal, uiView, context)
        return nil
    }
}

@MainActor
private final class UIViewRepresentableStorage<R: UIViewRepresentable> {
    let coordinator: R.Coordinator
    let uiView: R.UIViewType

    init(coordinator: R.Coordinator, uiView: R.UIViewType) {
        self.coordinator = coordinator
        self.uiView = uiView
    }
}

extension UIViewRepresentable {
    @MainActor
    func _reconcileUIViewRepresentable(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = String(describing: Self.self)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props)
        )

        let storage: UIViewRepresentableStorage<Self>
        if let existing = node.stateBackings[_representableSlot] as? UIViewRepresentableStorage<Self> {
            storage = existing
        } else {
            let coordinator = makeCoordinator()
            let context = UIViewRepresentableContext<Self>(
                coordinator: coordinator,
                environment: environment
            )
            let uiView = makeUIView(context: context)
            #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
            if uiView.window == nil {
                uiView.window = UIWindow.primary
            }
            #endif
            storage = UIViewRepresentableStorage(coordinator: coordinator, uiView: uiView)
            node.stateBackings[_representableSlot] = storage
            node.cleanupActions.append { [storage] in
                Self.dismantleUIView(storage.uiView, coordinator: storage.coordinator)
            }
        }

        let context = UIViewRepresentableContext<Self>(
            coordinator: storage.coordinator,
            environment: environment
        )
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        TepHostingUIView.all(in: storage.uiView).forEach { $0.contentChanged = nil }
        #endif
        updateUIView(storage.uiView, context: context)
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        _showHostedViews(TepHostingUIView.all(in: storage.uiView), on: node, reconciler: reconciler, environment: environment)
        #endif
    }
}

@MainActor
public struct UIViewControllerRepresentableContext<Representable: UIViewControllerRepresentable> {
    public let coordinator: Representable.Coordinator
    public var transaction: Transaction
    public let environment: EnvironmentValues

    public init(
        coordinator: Representable.Coordinator,
        environment: EnvironmentValues,
        transaction: Transaction = Transaction()
    ) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
    }
}

@MainActor @preconcurrency
public protocol UIViewControllerRepresentable: View where Body == Never {
    associatedtype UIViewControllerType: UIViewController
    associatedtype Coordinator = Void

    typealias Context = UIViewControllerRepresentableContext<Self>

    func makeUIViewController(context: Context) -> UIViewControllerType
    func updateUIViewController(_ uiViewController: UIViewControllerType, context: Context)
    static func dismantleUIViewController(_ uiViewController: UIViewControllerType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiViewController: UIViewControllerType,
        context: Context
    ) -> CGSize?
}

public extension UIViewControllerRepresentable where Coordinator == Void {
    func makeCoordinator() -> Void { () }
}

public extension UIViewControllerRepresentable {
    var body: Never { fatalError("UIViewControllerRepresentable.body should never be called") }

    static func dismantleUIViewController(_ uiViewController: UIViewControllerType, coordinator: Coordinator) {
        _ = (uiViewController, coordinator)
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiViewController: UIViewControllerType,
        context: Context
    ) -> CGSize? {
        _ = (proposal, uiViewController, context)
        return nil
    }
}

@MainActor
private final class UIViewControllerRepresentableStorage<R: UIViewControllerRepresentable> {
    let coordinator: R.Coordinator
    let controller: R.UIViewControllerType

    init(coordinator: R.Coordinator, controller: R.UIViewControllerType) {
        self.coordinator = coordinator
        self.controller = controller
    }
}

extension UIViewControllerRepresentable {
    @MainActor
    func _reconcileUIViewControllerRepresentable(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = String(describing: Self.self)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props)
        )

        let storage: UIViewControllerRepresentableStorage<Self>
        if let existing = node.stateBackings[_representableSlot] as? UIViewControllerRepresentableStorage<Self> {
            storage = existing
        } else {
            let coordinator = makeCoordinator()
            let context = UIViewControllerRepresentableContext<Self>(
                coordinator: coordinator,
                environment: environment
            )
            let controller = makeUIViewController(context: context)
            #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
            if controller.view.window == nil {
                controller.view.window = UIWindow.primary
            }
            #endif
            storage = UIViewControllerRepresentableStorage(coordinator: coordinator, controller: controller)
            node.stateBackings[_representableSlot] = storage
            node.cleanupActions.append { [storage] in
                Self.dismantleUIViewController(storage.controller, coordinator: storage.coordinator)
            }
        }

        let context = UIViewControllerRepresentableContext<Self>(
            coordinator: storage.coordinator,
            environment: environment
        )
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        TepHostingUIView.all(in: storage.controller.view).forEach { $0.contentChanged = nil }
        #endif
        updateUIViewController(storage.controller, context: context)
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        _showHostedViews(TepHostingUIView.all(in: storage.controller.view), on: node, reconciler: reconciler, environment: environment)
        #endif
    }
}

/// Shows the SwiftUI content of the hosting views in a representable's view.
@MainActor
private func _showHostedViews(_ hosts: [any _TepContentHost], on node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues) {
    let nodeID = node.nodeID
    let children = hosts.enumerated().map { index, host in
        // Set after the representable's own update, so that one doesn't cause another.
        host.contentChanged = { [weak reconciler] in reconciler?.enqueueDirtyNodeFromAnyThread(nodeID) }
        let id = node.identity.appending(.slot(index))
        return reconciler.reconcile(
            view: host.content, existing: node.childrenByIdentity[id], identity: id,
            environment: environment, modifiers: ModifierContext(), parent: node
        )
    }
    reconciler.attachChildren(children, to: node)
}

#if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
public extension Image {
    nonisolated init(uiImage: UIImage) {
        if let png = uiImage.pngData() {
            self.init(data: png)
        } else {
            self.init(data: Data())
        }
    }
}

public extension Color {
    nonisolated init(uiColor: UIColor) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            self.init(red: Double(r), green: Double(g), blue: Double(b), opacity: Double(a))
        } else {
            self.init(.primary)
        }
    }

    @_disfavoredOverload
    nonisolated init(_ uiColor: UIColor) {
        self.init(uiColor: uiColor)
    }
}

public extension UIColor {
    convenience init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        self.init(
            red: CGFloat(resolved.red),
            green: CGFloat(resolved.green),
            blue: CGFloat(resolved.blue),
            alpha: CGFloat(resolved.opacity)
        )
    }
}
#endif
