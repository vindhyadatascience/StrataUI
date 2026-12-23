// `#Predicate` with localizedStandardContains, which search fields use. Foundation's macro takes that
// function only on Apple platforms.
//
// This `#Predicate` is Foundation's except for `@escaping`, which makes it the more specific one, so
// Swift prefers it. (With one input instead of any number it would be too, but then Foundation's wins for
// `$0.note?.localizedStandardContains(text) == true`.) It writes
// `a.localizedStandardContains(b)` as `a._tepSearched.contains(b)` and leaves the rest to Foundation's macro.
// That one calls only functions of its own module, so an overload could not add the function; a sequence
// that searches the text when asked whether it contains a string can.

#if !canImport(Darwin)
import Foundation

@freestanding(expression)
public macro Predicate<each Input>(
    _ body: @escaping (repeat each Input) -> Bool
) -> Foundation.Predicate<repeat each Input> =
    #externalMacro(module: "TepPreviewMacros", type: "TextPredicateMacro")

/// Foundation's own, under a name that the expansion of the one above can use.
@freestanding(expression)
public macro _TepFoundationPredicate<each Input>(
    _ body: (repeat each Input) -> Bool
) -> Foundation.Predicate<repeat each Input> =
    #externalMacro(module: "FoundationMacros", type: "PredicateMacro")

/// Text to search in. As a sequence its only element is the text; `contains` searches it.
public struct _TepSearchedText: Sequence, Sendable {
    let text: String

    public func makeIterator() -> CollectionOfOne<String>.Iterator { CollectionOfOne(text).makeIterator() }

    /// What `Sequence.contains(_:)` asks first.
    public func _customContainsEquatableElement(_ term: String) -> Bool? { text.localizedStandardContains(term) }
}

public extension StringProtocol {
    var _tepSearched: _TepSearchedText { _TepSearchedText(text: String(self)) }
}
#endif
