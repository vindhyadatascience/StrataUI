import TepCore
import Testing

@Suite("WidgetProperties storage")
struct WidgetPropertiesStorageTests {
    @Test("Properties are one reference wide and keep value semantics")
    func copyOnWriteKeepsValueSemantics() {
        #expect(MemoryLayout<WidgetProperties>.size == MemoryLayout<Int>.size)

        var original = WidgetProperties()
        original.text = "North"
        original.frame = nil
        var copy = original
        #expect(copy == original)

        copy.text = "South"
        #expect(original.text == "North")
        #expect(copy.text == "South")
        #expect(copy != original)

        copy.text = "North"
        #expect(copy == original)
        #expect(copy.hashValue == original.hashValue)
        #expect(WidgetProperties() == WidgetProperties(WidgetProperties.Values()))
    }
}
