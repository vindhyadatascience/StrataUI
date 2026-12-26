// Images that the app draws itself.

import Foundation

extension Image {
    /// What `Image(size:renderer:)` draws. It is drawn at the size it is shown at, so it stays sharp.
    final class Drawing: Sendable {
        let size: CGSize
        let opaque: Bool
        let colorMode: ColorRenderingMode
        let renderer: @MainActor @Sendable (inout GraphicsContext) -> Void

        init(size: CGSize, opaque: Bool, colorMode: ColorRenderingMode, renderer: @escaping @MainActor @Sendable (inout GraphicsContext) -> Void) {
            (self.size, self.opaque, self.colorMode, self.renderer) = (size, opaque, colorMode, renderer)
        }

        /// What is outside its size isn't seen.
        func draw(in rect: CGRect, _ context: GraphicsContext) {
            guard size.width > 0, size.height > 0 else { return }
            var context = context
            context.translateBy(x: rect.minX, y: rect.minY)
            context.scaleBy(x: rect.width / size.width, y: rect.height / size.height)
            context.clip(to: CGRect(origin: .zero, size: size))
            // A canvas draws on the main actor.
            nonisolated(unsafe) var drawn = context
            MainActor.assumeIsolated { renderer(&drawn) }
        }
    }

    nonisolated public init(
        size: CGSize, label: Text? = nil, opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear,
        renderer: @escaping @MainActor (inout GraphicsContext) -> Void
    ) {
        nonisolated(unsafe) let renderer = renderer
        self.init(drawing: Drawing(size: size, opaque: opaque, colorMode: colorMode) { renderer(&$0) }, label: label)
    }

    /// The image for an appearance.
    nonisolated func source(for scheme: ColorScheme) -> ImageSource {
        guard let asset else { return source }
        return .filePath((scheme == .dark ? asset.dark ?? asset.light : asset.light).path)
    }

    /// In points, if it is known.
    nonisolated var naturalSize: CGSize? {
        if let drawing { return drawing.size }
        if let size = asset?.light.size { return CGSize(width: size.width, height: size.height) }
        if case .data = source, let data = rawData, let pixels = _tepParseImagePixelSize(from: data) {
            let scale = dataScale > 0 ? dataScale : 1
            return CGSize(width: Double(pixels.width) / scale, height: Double(pixels.height) / scale)
        }
        return nil
    }

    @MainActor
    func _reconcile(
        _ drawing: Drawing, into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let canvas = Canvas(opaque: drawing.opaque, colorMode: drawing.colorMode) { context, size in
            drawing.draw(in: CGRect(origin: .zero, size: size), context)
        }
        var modifiers = modifiers
        // One that the app describes itself is read.
        if isDecorative, modifiers.accessibilityLabel == nil { modifiers.accessibilityHidden = modifiers.accessibilityHidden ?? true }
        if let label = accessibilityLabelText, modifiers.accessibilityLabel == nil { modifiers.accessibilityLabel = label }
        guard isResizable else {
            return canvas.frame(width: drawing.size.width, height: drawing.size.height)
                ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
        // Other views have no ratio of their own, so it is said here.
        let mode = contentMode ?? modifiers.aspectRatioContentMode.map { $0 == "fill" ? .fill : .fit }
        let own = drawing.size.width > 0 && drawing.size.height > 0 ? Double(drawing.size.width / drawing.size.height) : nil
        guard let mode, let ratio = explicitAspectRatio ?? modifiers.aspectRatio ?? own else {
            return canvas._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
        (modifiers.aspectRatioContentMode, modifiers.aspectRatio) = (nil, nil)
        canvas.aspectRatio(CGFloat(ratio), contentMode: mode)
            ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }
}
