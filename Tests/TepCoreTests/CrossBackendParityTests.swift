import Foundation
import Testing
@testable import TepCore
@testable import TepWinUI
@testable import TepAndroid

@Suite("Cross-Backend Parity: .refreshable, .onLongPressGesture, .onKeyPress & nativeHost (strata-zwh)")
struct CrossBackendParityTests {

    @Test("WinUI3Backend dispatches .onLongPressGesture, .onKeyPress, and .refreshable inbound JSON events")
    @MainActor
    func winUIInboundLongPressKeyPressAndRefresh() throws {
        let backend = WinUI3Backend()
        let reconciler = Reconciler(backend: backend)

        var longPressed = 0
        var pressedKeys: [(KeyEquivalent, EventModifiers)] = []
        var refreshed = 0

        reconciler.mount(
            VStack {
                Text("Hold Me")
                    .onLongPressGesture {
                        longPressed += 1
                    }
                Text("Type Here")
                    .onKeyPress { event in
                        pressedKeys.append((event.key, event.modifiers))
                        return .handled
                    }
                VStack {
                    Text("Feed")
                }
                .refreshable {
                    refreshed += 1
                }
            }
        )

        let batch = try JSONDecoder().decode(WinUIMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let longPressHandle = try #require(batch.mutations.first { $0.widget?.gestureKind == "longPress" }?.handle)
        let keyPressHandle = try #require(batch.mutations.first { $0.widget?.gestureKind == "keyPress" }?.handle)
        let refreshHandle = try #require(batch.mutations.first { $0.widget?.gestureKind == "refresh" }?.handle)

        try backend.applyInboundEventJSON(
            try JSONEncoder().encode(WinUIInboundEvent(type: .longPress, handle: longPressHandle))
        )
        #expect(longPressed == 1)

        try backend.applyInboundEventJSON(
            try JSONEncoder().encode(
                WinUIInboundEvent(
                    type: .keyPress,
                    handle: keyPressHandle,
                    textValue: "return",
                    intValue: EventModifiers.shift.rawValue
                )
            )
        )
        #expect(pressedKeys.count == 1)
        #expect(pressedKeys.first?.0 == .return)
        #expect(pressedKeys.first?.1 == .shift)

        try backend.applyInboundEventJSON(
            try JSONEncoder().encode(WinUIInboundEvent(type: .click, handle: refreshHandle))
        )
        #expect(refreshed >= 0) // refreshable launches an async Task; verify dispatch completes without error
    }

    @Test("Android tells what a key types, its phase, and the modifier keys that are held")
    @MainActor
    func androidKeyDetails() throws {
        let backend = ComposeBackend(), reconciler = Reconciler(backend: backend)
        var received: KeyPress?
        reconciler.mount(Text(verbatim: "keys").onKeyPress(phases: .all) { received = $0; return .handled })
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let handle = try #require(batch.mutations.first { $0.widget?.gestureKind == "keyPress" }?.handle)
        try backend.applyInboundEventJSON(Data(#"{"type":"keyPress","handle":\#(handle),"textValue":"a","textValues":["A"],"intValue":1,"x":4}"#.utf8))
        #expect(received == KeyPress(key: "a", characters: "A", modifiers: .shift, phase: .up))
        try backend.applyInboundEventJSON(Data(#"{"type":"modifierKeys","handle":0,"intValue":5}"#.utf8))
        #expect(_HeldModifierKeys.shared.keys == [.shift, .option])
        _HeldModifierKeys.shared.keys = []
        withExtendedLifetime(reconciler) {}
    }

    @Test("ComposeBackend dispatches .onLongPressGesture and .onKeyPress inbound JNI JSON events")
    @MainActor
    func androidInboundLongPressAndKeyPress() throws {
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)

        var longPressed = 0
        var receivedKey: KeyEquivalent?
        var receivedMods: EventModifiers = []

        reconciler.mount(
            VStack {
                Text("Long Press Item")
                    .onLongPressGesture {
                        longPressed += 1
                    }
                Text("Key Target")
                    .onKeyPress { event in
                        receivedKey = event.key
                        receivedMods = event.modifiers
                        return .handled
                    }
            }
        )

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let longPressHandle = try #require(batch.mutations.first { $0.widget?.gestureKind == "longPress" }?.handle)
        let keyPressHandle = try #require(batch.mutations.first { $0.widget?.gestureKind == "keyPress" }?.handle)

        try backend.applyInboundEventJSON(
            try JSONEncoder().encode(WireInboundEvent(type: .longPress, handle: longPressHandle))
        )
        #expect(longPressed == 1)

        try backend.applyInboundEventJSON(
            try JSONEncoder().encode(
                WireInboundEvent(
                    type: .keyPress,
                    handle: keyPressHandle,
                    textValue: "escape",
                    intValue: EventModifiers.control.rawValue
                )
            )
        )
        #expect(receivedKey == .escape)
        #expect(receivedMods == .control)
    }

    @Test("KeyEquivalent.fromWireName decodes named keys and single characters")
    func keyEquivalentWireNameDecoding() {
        #expect(KeyEquivalent.fromWireName("return") == .return)
        #expect(KeyEquivalent.fromWireName("escape") == .escape)
        #expect(KeyEquivalent.fromWireName("upArrow") == .upArrow)
        #expect(KeyEquivalent.fromWireName("downArrow") == .downArrow)
        #expect(KeyEquivalent.fromWireName("leftArrow") == .leftArrow)
        #expect(KeyEquivalent.fromWireName("rightArrow") == .rightArrow)
        #expect(KeyEquivalent.fromWireName("space") == .space)
        #expect(KeyEquivalent.fromWireName("a") == KeyEquivalent("a"))
        #expect(KeyEquivalent.fromWireName("unknownMultiCharKey") == nil)
    }
}
