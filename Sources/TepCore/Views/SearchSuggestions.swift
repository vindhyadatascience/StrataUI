import Foundation

private struct SearchSuggestionsKey: EnvironmentKey {
    static var defaultValue: AnyView? { nil }
}

private struct CompleteSearchKey: EnvironmentKey {
    static var defaultValue: (@MainActor (String) -> Void)? { nil }
}

extension EnvironmentValues {
    var searchSuggestions: AnyView? {
        get { self[SearchSuggestionsKey.self] }
        set { self[SearchSuggestionsKey.self] = newValue }
    }

    /// In suggestions: searches for this text.
    var completeSearch: (@MainActor (String) -> Void)? {
        get { self[CompleteSearchKey.self] }
        set { self[CompleteSearchKey.self] = newValue }
    }
}

public extension View {
    /// Shown under the search field of `.searchable` while it is in use: until one is chosen or
    /// the field loses the focus.
    func searchSuggestions<S: View>(@ViewBuilder _ suggestions: () -> S) -> some View {
        let suggestions = AnyView(suggestions())
        return transformEnvironment(\.searchSuggestions) { $0 = suggestions }
    }

    /// Choosing this suggestion searches for `completion`.
    func searchCompletion(_ completion: String) -> some View {
        _SearchCompletion(content: self, completion: completion)
    }
}

private struct _SearchCompletion<Content: View>: View {
    let content: Content
    let completion: String
    @Environment(\.completeSearch) private var complete

    @ViewBuilder var body: some View {
        if let complete {
            Button { complete(completion) } label: { content.frame(maxWidth: .infinity, alignment: .leading) }
                .buttonStyle(.plain)
        } else {
            content
        }
    }
}

/// Whether the suggestions of a search field are shown.
@MainActor
final class _SearchSuggesting {
    private(set) var isShown = false
    private var hiding: Task<Void, Never>?
    var changed: (@MainActor () -> Void)?

    func set(_ shows: Bool) {
        hiding?.cancel()
        hiding = nil
        guard shows != isShown else { return }
        isShown = shows
        changed?()
    }

    /// Clicking a suggestion takes the focus from the field first: it must still be there for the click.
    func fieldLostFocus() {
        hiding?.cancel()
        hiding = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { self?.set(false) }
        }
    }
}
