import Foundation
import Testing
@testable import TepCore

@Suite("Sliders")
@MainActor
struct SliderTests {
    @Observable
    fileprivate final class Level { var value = 4.0; var events: [String] = [] }

    private func slider(in backend: MockBackend) throws -> (handle: WidgetHandle, properties: WidgetProperties) {
        let found = try #require(backend.widgets.first { $0.value.descriptor.kind == .slider })
        return (found.key, found.value.descriptor.properties)
    }

    private func mounted(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    @Test("Ticks, a neutral value, bounds to choose from and a hidden thumb reach the host")
    func details() throws {
        let level = Level()
        let value = Binding(get: { level.value }, set: { level.value = $0 })
        let (backend, _) = mounted(
            Slider(value: value, in: 0...10, neutralValue: 5, enabledBounds: 2...6) { Text("Volume") } ticks: {
                SliderTick(1)
                SliderTick("Five", 5)
                if level.value > 3 { SliderTick(9) { Text("Nine") } }
                SliderTickContentForEach([7.0, 8.0], id: \.self) { SliderTick($0) }
                SliderTick(11)
            }
            .sliderThumbVisibility(.hidden)
        )
        let (handle, properties) = try slider(in: backend)
        let details = try #require(properties.sliderDetails)
        #expect(details.ticks.map(\.value) == [1, 5, 9, 7, 8] && details.ticks.map(\.label) == [nil, "Five", "Nine", nil, nil])
        #expect(details.neutralValue == 5 && details.enabledLower == 2 && details.enabledUpper == 6 && details.hidesThumb)
        #expect(properties.accessibilityLabel == "Volume")
        backend.setDoubleValue(handle, value: 9)
        #expect(level.value == 6)
        backend.setDoubleValue(handle, value: 0)
        #expect(level.value == 2)
    }

    @Test("Values are whole steps from the low end, also at the end of what can be chosen")
    func steps() throws {
        let level = Level()
        let value = Binding(get: { level.value }, set: { level.value = $0 })
        let (backend, _) = mounted(
            Slider(value: value, in: 1...10, step: 2, enabledBounds: 2...8) { Text("Volume") } tick: { $0 == 5 ? SliderTick("Half", $0) : nil }
        )
        let (handle, properties) = try slider(in: backend)
        #expect(properties.sliderDetails?.ticks.map(\.value) == [1, 3, 5, 7, 9])
        #expect(properties.sliderDetails?.ticks.map(\.label) == [nil, nil, "Half", nil, nil])
        for (sent, expected) in [(5.9, 5.0), (6.1, 7), (10, 7), (1, 3)] {
            backend.setDoubleValue(handle, value: sent)
            #expect(level.value == expected)
        }
    }

    @Test("The labels stand around the slider, and what names it stays with it")
    func labels() throws {
        func view(hidden: Bool) -> some View {
            Slider(value: .constant(4.0), in: 0...10) { Text("Volume") } minimumValueLabel: { Text("lo") } maximumValueLabel: { Text("hi") }
                .labelsVisibility(hidden ? .hidden : .visible).accessibilityIdentifier("level")
        }
        func texts(_ backend: MockBackend) -> [String] {
            backend.widgets.sorted { $0.key.rawValue < $1.key.rawValue }.compactMap { $0.value.descriptor.kind == .text ? $0.value.descriptor.properties.text : nil }
        }
        let (shown, _) = mounted(view(hidden: false))
        #expect(Set(texts(shown)) == ["Volume", "lo", "hi"])
        #expect(try slider(in: shown).properties.accessibilityIdentifier == "level")
        #expect(shown.widgets.values.filter { $0.descriptor.properties.accessibilityIdentifier == "level" }.count == 1)
        let (hidden, _) = mounted(view(hidden: true))
        #expect(Set(texts(hidden)) == ["lo", "hi"])
        #expect(try slider(in: hidden).properties.accessibilityLabel == "Volume")
        let (plain, _) = mounted(Slider(value: .constant(4.0), in: 0...10))
        #expect(plain.widgets.values.allSatisfy { $0.descriptor.kind != .hStack })
    }

    @Test("Editing begins when the thumb is taken and ends when it is let go")
    func editing() throws {
        let level = Level()
        let value = Binding(get: { level.value }, set: { level.value = $0; level.events.append("\(Int($0))") })
        let (backend, reconciler) = mounted(Slider(value: value, in: 0...10) { level.events.append($0 ? "begin" : "end") })
        let handle = try slider(in: backend).handle
        backend.setToggle(handle, isOn: true)
        for next in [5.0, 6, 6] {
            backend.setDoubleValue(handle, value: next)
            reconciler.flushIfNeeded()
        }
        backend.setToggle(handle, isOn: false)
        backend.setToggle(handle, isOn: false)
        #expect(level.events == ["begin", "5", "6", "end"])
        // A key, or a host that doesn't tell.
        backend.setDoubleValue(handle, value: 7)
        #expect(level.events.suffix(3) == ["begin", "7", "end"])
    }
}
