import Foundation
@testable import TepCore
import Testing

@Suite("View identity")
struct ViewIdentityTests {
    private func path(_ depth: Int, last: IdentityComponent = .branch(true)) -> ViewIdentity {
        (0..<depth).reduce(ViewIdentity.root) { $0.appending(.slot($1)) }.appending(last)
    }

    @Test("Paths are equal if all their components are")
    func equality() {
        #expect(path(20) == path(20))
        #expect(path(20).hashValue == path(20).hashValue)
        #expect(path(20) == ViewIdentity(components: path(20).components))
        #expect(path(20) != path(20, last: .branch(false)))
        #expect(path(20) != path(21))
        let (one, other) = (ViewIdentity.root.appending(.slot(1)), ViewIdentity.root.appending(.slot(2)))
        #expect(one.appending(.slot(3)) != other.appending(.slot(3)))
        #expect(ViewIdentity(components: []) == ViewIdentity(components: []))
        #expect(ViewIdentity(components: []) != .root)
    }

    @Test("A path made at once is the one made step by step")
    func madeAtOnce() {
        // The last three print alike and are different ids.
        let ids: [IdentityComponent] = [
            .slot(1), .branch(true), .explicit(AnyHashableSendable("1")), .explicit(AnyHashableSendable(1)),
            .explicit(AnyHashableSendable(Substring("1"))), .explicit(AnyHashableSendable(Character("1"))),
        ]
        var paths: [ViewIdentity] = []
        for first in ids {
            for second in ids {
                let steps = ViewIdentity.root.appending(first).appending(second)
                let atOnce = ViewIdentity(components: [.root, first, second])
                #expect(steps == atOnce)
                #expect(steps.hashValue == atOnce.hashValue)
                paths.append(steps)
            }
        }
        for (index, path) in paths.enumerated() {
            #expect(paths.firstIndex(of: path) == index)
        }
    }

    /// Neither comparing nor releasing it may need a stack as deep as the path.
    @Test("A very long path does not run out of stack")
    func longPath() {
        let done = DispatchSemaphore(value: 0)
        let thread = Thread {
            let paths = [0, 0].map { (0..<100_000).reduce(ViewIdentity(components: [.slot($0)])) { $0.appending(.slot($1)) } }
            #expect(paths[0] == paths[1])
            #expect(paths[0].components.count == 100_001)
            done.signal()
        }
        thread.stackSize = 512 * 1024
        thread.start()
        done.wait()
        while !thread.isFinished { Thread.sleep(forTimeInterval: 0.001) }
    }

    @Test("A path tells its components")
    func components() {
        let path = ViewIdentity.root.appending(.slot(4)).appending(.branch(false))
        #expect(path.components == [.root, .slot(4), .branch(false)])
        #expect(path.depth == 3)
        #expect(path.last == .branch(false))
        #expect(path.component(below: 0) == .root)
        #expect(path.component(below: 1) == .slot(4))
        #expect(path.component(below: 3) == nil)
    }

    @Test("A view deep in the tree does not hash the path above it again")
    func hashesOnce() {
        final class Count { var hashes = 0 }
        struct Key: Hashable {
            let count: Count
            static func == (lhs: Key, rhs: Key) -> Bool { lhs.count === rhs.count }
            func hash(into hasher: inout Hasher) { count.hashes += 1 }
        }
        let count = Count()
        let row = ViewIdentity.root.appending(.explicit(AnyHashableSendable(Key(count: count))))
        let hashes = count.hashes
        let below = (0..<50).reduce(row) { $0.appending(.slot($1)) }
        #expect(Set([below, below.appending(.slot(1)), row]).contains(below))
        #expect(count.hashes == hashes)
    }
}
