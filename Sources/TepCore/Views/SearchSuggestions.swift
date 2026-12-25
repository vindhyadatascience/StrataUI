import Foundation

private struct SearchSuggestionsKey: EnvironmentKey {
    static var defaultValue: _SearchSuggestions? { nil }
}

private struct CompleteSearchKey: EnvironmentKey {
    static var defaultValue: (@MainActor (String) -> Void)? { nil }
}

extension EnvironmentValues {
    var searchSuggestions: _SearchSuggestions? {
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
        let views = suggestions()
        let suggestions = _SearchSuggestions(views: AnyView(views), isEmpty: _extractEntries(from: views).isEmpty)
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

struct _SearchSuggestions {
    let views: AnyView
    /// None for this text: then there is nothing to show over what is found.
    let isEmpty: Bool

    @MainActor func with(_ others: _SearchSuggestions?) -> _SearchSuggestions {
        guard let others else { return self }
        return _SearchSuggestions(views: AnyView(TupleView(views, others.views)), isEmpty: isEmpty && others.isEmpty)
    }
}

/// Whether the person is searching: `isPresented` of `.searchable`, and the focus of its field.
@MainActor
final class _SearchPresenting {
    /// Nil until the field had the focus or the app asked for it.
    private(set) var hasFocus: Bool?
    private var last = false

    /// The app shows the search or ends it.
    func follow(_ isPresented: Binding<Bool>?, text: Binding<String>) {
        guard let isPresented, isPresented.wrappedValue != last else { return }
        last.toggle()
        hasFocus = last
        // Not while views are evaluated.
        if !last, !text.wrappedValue.isEmpty { Task { text.wrappedValue = "" } }
    }

    /// Whether this changes anything.
    func fieldChangedFocus(_ isFocused: Bool, _ isPresented: Binding<Bool>?, text: Binding<String>) -> Bool {
        let changes = isFocused != (hasFocus ?? false)
        hasFocus = isFocused
        // The search goes on without the focus while there is a text.
        if isFocused || text.wrappedValue.isEmpty { present(isFocused, isPresented) }
        return changes
    }

    func end(_ isPresented: Binding<Bool>?) -> Bool {
        defer { hasFocus = hasFocus.map { _ in false } }
        present(false, isPresented)
        return hasFocus == true
    }

    private func present(_ isShown: Bool, _ isPresented: Binding<Bool>?) {
        guard let isPresented, isPresented.wrappedValue != isShown else { return }
        last = isShown
        isPresented.wrappedValue = isShown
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

    /// For the focus that the app asks for: a host need not tell of that, as the app knows.
    func follow(_ properties: WidgetProperties, after last: WidgetDescriptor?) {
        guard let isFocused = properties.isFocused, isFocused != (last?.properties.isFocused ?? false) else { return }
        // Not while views are evaluated.
        Task { if isFocused { set(true) } else { fieldLostFocus() } }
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
