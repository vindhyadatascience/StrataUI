import Foundation
import TepWinUI
import Testing
@testable import TepCore

/// strata-637.9: animation, transition and drag-and-drop data reach the WinUI wire, and drop
/// events come back to the view's handlers.
@Suite("Animation, transitions and drag & drop on the WinUI wire")
@MainActor
struct MotionWireTests {
    @Test("Node payload carries .animation, .transition, .draggable and .dropDestination")
    func payloadCarriesMotionFields() {
        var props = WidgetProperties()
        props.animationName = "easeInOut(1.0)"
        props.transitionName = "scale"
        props.dragPayload = "tepui payload"
        props.acceptsDrop = true
        let payload = WinUIWidgetPayload(descriptor: WidgetDescriptor(kind: .group, properties: props))
        #expect(payload.animationName == "easeInOut(1.0)")
        #expect(payload.transitionName == "scale")
        #expect(payload.dragPayload == "tepui payload")
        #expect(payload.acceptsDrop == true)
    }

    @Test("withAnimation tags the next batch once; batches outside it carry none")
    func withAnimationTagsNextBatch() throws {
        let backend = WinUI3Backend()
        _ = TepAnimationContext.shared.takePendingBatchAnimation()
        withAnimation(.easeInOut(duration: 1)) {}
        let animated = try JSONDecoder().decode(WinUIMutationBatch.self, from: backend.drainEncodedBatchJSON())
        #expect(animated.animationName == "easeInOut(1.0)")
        let plain = try JSONDecoder().decode(WinUIMutationBatch.self, from: backend.drainEncodedBatchJSON())
        #expect(plain.animationName == nil)
        withAnimation(nil) {}
        #expect(TepAnimationContext.shared.takePendingBatchAnimation() == nil)
    }

    @Test("Drop and drag-hover events reach the .dropDestination handlers")
    func dropEventsReachHandlers() throws {
        let backend = WinUI3Backend()
        let handle = WidgetHandle(rawValue: 42)
        var dropped: [String] = []
        var targeted: [Bool] = []
        backend.setDropReceived({ items in dropped = items; return true }, for: handle)
        backend.setHoverChanged({ targeted.append($0) }, for: handle)

        let encoder = JSONEncoder()
        try backend.applyInboundEventJSON(encoder.encode(WinUIInboundEvent(type: .hoverChanged, handle: 42, boolValue: true)))
        try backend.applyInboundEventJSON(encoder.encode(WinUIInboundEvent(type: .drop, handle: 42, textValues: ["a", "b"])))
        try backend.applyInboundEventJSON(encoder.encode(WinUIInboundEvent(type: .hoverChanged, handle: 42, boolValue: false)))
        #expect(dropped == ["a", "b"])
        #expect(targeted == [true, false])

        // The host's own JSON (C# anonymous object) decodes too.
        try backend.applyInboundEventJSON(Data(#"{"type":"drop","handle":42,"textValues":["c"]}"#.utf8))
        #expect(dropped == ["c"])
    }
}
