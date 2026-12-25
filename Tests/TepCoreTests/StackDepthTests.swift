import Testing
import DropInSwiftUISample
@testable import TepCore

/// Windows threads have 1 MB of stack, and an app's views nest deeply.
@Suite("Stack use") @MainActor
struct StackDepthTests {
    @MainActor private final class Places { var addresses: [Int] = [] }

    /// Notes how far the stack has grown each time it is built.
    private struct Level: View {
        let depth: Int
        let places: Places

        var body: some View {
            var here = 0
            withUnsafePointer(to: &here) { places.addresses.append(Int(bitPattern: $0)) }
            return VStack {
                if depth > 0 {
                    AnyView(Level(depth: depth - 1, places: places)).padding(1).font(.body).disabled(false)
                }
            }
        }
    }

    @Test("A nested view takes little of the stack")
    func nesting() throws {
        let places = Places()
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        reconciler.mount(Level(depth: 8, places: places))
        let first = try #require(places.addresses.first), last = try #require(places.addresses.last)
        #expect(places.addresses.count == 9)
        // Eight nodes a level: the view, a stack, a condition, three modifiers, AnyView and the next.
        let perLevel = abs(first - last) / 8
        // 18 KB when this was written; with large structs passed by value it was 125 KB.
        #expect(perLevel < 45_000, "\(perLevel)")
    }

    #if os(Linux)
    /// Fills what is below the stack with a pattern, and looks how much of it `work` wrote over.
    @inline(never)
    private func peak(of work: () -> Void) -> Int {
        let room = 4_000_000, gap = 16_384
        var here = 0
        let top = withUnsafeMutablePointer(to: &here) { Int(bitPattern: $0) } & ~15
        let words = (room - gap) / 8
        guard let low = UnsafeMutablePointer<UInt64>(bitPattern: top - room) else { return 0 }
        let pattern: UInt64 = 0x5AFE_57AC_5AFE_57AC
        for index in 0..<words { low[index] = pattern }
        work()
        let untouched = (0..<words).first { low[$0] != pattern } ?? words
        return room - untouched * 8
    }

    @Test("The drop-in sample is far from the end of a Windows thread's stack, also when it changes")
    func sample() {
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        let mounting = peak { reconciler.mount(DropInSampleView()) }
        let updating = peak { reconciler.mount(DropInSampleView()) }
        // 0.34 MB when this was written, and 1.09 MB when stacks held their content by value.
        #expect(max(mounting, updating) < 500_000)
    }
    #endif
}
