import Foundation
import Testing
@testable import TepCore
@testable import TepGTK
@testable import TepWinUI
@testable import TepAndroid

@Suite("Visual & Layout Parity: .aspectRatio, .fixedSize, .scaleEffect, .rotationEffect & .offset (strata-487)")
struct VisualLayoutParityTests {

    @Test("TepCore propagates aspectRatio, fixedSize, scaleEffect, rotationEffect, and offset into WidgetProperties")
    @MainActor
    func corePropagatesVisualAndLayoutModifiers() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            VStack {
                Text("Unwrapped Headline")
                    .fixedSize(horizontal: true, vertical: false)
                    .offset(x: 12, y: -4)
                    .rotationEffect(.degrees(15))
                    .scaleEffect(x: 1.25, y: 0.75)

                Color.blue
                    .frame(width: 160)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)

                Image(systemName: "photo")
                    .resizable()
                    .aspectRatio(2.0, contentMode: .fill)
            }
        )

        let textProps = try #require(
            backend.widgets.values.first { $0.descriptor.kind == .text }?.descriptor.properties
        )
        #expect(textProps.fixedSizeHorizontal == true)
        #expect(textProps.fixedSizeVertical == false)
        #expect(textProps.offsetX == 12)
        #expect(textProps.offsetY == -4)
        #expect(abs((textProps.rotationDegrees ?? 0) - 15) < 0.0001)
        // Scaled after it was turned, so by another widget: one widget scales first.
        let text = try #require(backend.widgets.values.first { $0.descriptor.kind == .text })
        let scaled = try #require(backend.widgets.values.first { $0.children.contains(text.handle) }?.descriptor.properties)
        #expect(scaled.scaleX == 1.25)
        #expect(scaled.scaleY == 0.75)

        let colorProps = try #require(
            backend.widgets.values.first { $0.descriptor.kind == .color }?.descriptor.properties
        )
        #expect(colorProps.aspectRatio == 16.0 / 9.0)
        #expect(colorProps.aspectRatioContentMode == "fit")

        let imageProps = try #require(
            backend.widgets.values.first { $0.descriptor.kind == .image }?.descriptor.properties
        )
        #expect(imageProps.aspectRatio == 2.0)
        #expect(imageProps.aspectRatioContentMode == "fill")
        #expect(imageProps.imageContentMode == "fill")
    }

    @Test("GTK4StyleRenderer emits CSS transform for translate/rotate/scale and WinUI/Android wire payloads carry all fields")
    @MainActor
    func backendsSerializeTransformsAspectAndFixedSize() throws {
        var props = WidgetProperties()
        props.text = "Transformed"
        props.offsetX = 10
        props.offsetY = -6
        props.rotationDegrees = 30
        props.scaleX = 1.5
        props.scaleY = 1.2
        props.aspectRatio = 1.5
        props.aspectRatioContentMode = "fit"
        props.fixedSizeHorizontal = true
        props.fixedSizeVertical = false

        let descriptor = WidgetDescriptor(kind: .text, properties: props)

        // 1. GTK4 CSS transform output
        let css = GTK4StyleRenderer.cssRules(for: props, handle: WidgetHandle(rawValue: 7), kind: .text)
        #expect(css.contains("transform:"))
        #expect(css.contains("translate(10.0px, -6.0px)"))
        #expect(css.contains("rotate(30.0deg)"))
        #expect(css.contains("scale(1.5, 1.2)"))

        // 2. WinUI 3 wire JSON payload
        let winPayload = WinUIWidgetPayload(descriptor: descriptor)
        #expect(winPayload.offsetX == 10)
        #expect(winPayload.offsetY == -6)
        #expect(winPayload.rotationDegrees == 30)
        #expect(winPayload.scaleX == 1.5)
        #expect(winPayload.scaleY == 1.2)
        #expect(winPayload.aspectRatio == 1.5)
        #expect(winPayload.aspectRatioContentMode == "fit")
        #expect(winPayload.fixedSizeHorizontal == true)
        #expect(winPayload.fixedSizeVertical == false)

        // 3. Android Compose wire JSON payload
        let androidPayload = WireWidgetPayload(descriptor: descriptor)
        #expect(androidPayload.offsetX == 10)
        #expect(androidPayload.offsetY == -6)
        #expect(androidPayload.rotationDegrees == 30)
        #expect(androidPayload.scaleX == 1.5)
        #expect(androidPayload.scaleY == 1.2)
        #expect(androidPayload.aspectRatio == 1.5)
        #expect(androidPayload.aspectRatioContentMode == "fit")
        #expect(androidPayload.fixedSizeHorizontal == true)
        #expect(androidPayload.fixedSizeVertical == false)
    }
}
