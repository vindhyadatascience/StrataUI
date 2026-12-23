import Foundation
import Testing
@testable import TepCore

@Suite("Transitions as types")
@MainActor
struct TransitionTypeTests {
    private func effect(_ transition: some Transition, isRemoval: Bool) -> TransitionEffect {
        TransitionEffect(name: AnyTransition(transition).name, isRemoval: isRemoval)
    }

    @Test("push comes in from one edge and leaves at the other")
    func push() {
        #expect(effect(.push(from: .trailing), isRemoval: false).shift == CGSize(width: 1, height: 0))
        #expect(effect(.push(from: .trailing), isRemoval: true).shift == CGSize(width: -1, height: 0))
        #expect(effect(.push(from: .top), isRemoval: true).shift == CGSize(width: 0, height: 1))
        #expect(effect(.push(from: .top), isRemoval: true).opacity == 0)
    }

    @Test("blurReplace blurs on the way, and is sharp when it has arrived")
    func blur() {
        var values = WidgetProperties.Values()
        effect(.blurReplace, isRemoval: false).apply(0.5, to: &values)
        #expect(values.blurRadius == 6 && values.opacity == 0.5)
        #expect(effect(.blurReplace(.upUp), isRemoval: true).scale > 1)
        #expect(effect(.blurReplace(.downUp), isRemoval: true).scale < 1)
    }

    @Test("Each type means the same as its name in AnyTransition")
    func same() {
        #expect(AnyTransition(.slide) == .slide)
        #expect(AnyTransition(.move(edge: .top)) == AnyTransition.move(edge: .top))
        #expect(AnyTransition(.offset(x: 3)) == AnyTransition.offset(x: 3))
        let mixed = AsymmetricTransition(insertion: .scale(0.5).combined(with: .opacity), removal: .identity)
        #expect(effect(mixed, isRemoval: false).scale == 0.5 && effect(mixed, isRemoval: false).opacity == 0)
        #expect(effect(mixed, isRemoval: true) == TransitionEffect())
    }

    @Test("transition takes both forms, and hosts get the name")
    func view() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { Text("a").transition(.opacity); Text("b").transition(.blurReplace); Text("c").transition(BlurReplaceTransition(configuration: .upUp)) })
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties.transitionName) == ["opacity", "blurReplace(downUp)", "blurReplace(upUp)"])
    }
}
