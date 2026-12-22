import Foundation
import TepCore

private struct ModelContextKey: EnvironmentKey {
    /// As in SwiftData, a view outside any `.modelContainer` gets an empty context.
    static let defaultValue: ModelContext = {
        do {
            return ModelContext(try ModelContainer(for: Schema([]), configurations: ModelConfiguration(isStoredInMemoryOnly: true)))
        } catch { fatalError("An in-memory container cannot fail to open: \(error)") }
    }()
}

extension EnvironmentValues {
    public var modelContext: ModelContext {
        get { self[ModelContextKey.self] }
        set { self[ModelContextKey.self] = newValue }
    }
}

/// Fetches models and updates the view when the result may have changed. `@Query` is a macro, as in
/// SwiftData, that keeps one of these in `_name`: `@Query var trips: [Trip]` does not say enough for
/// a property wrapper's types to be inferred.
@MainActor @preconcurrency
public struct Query<Element: PersistentModel, Result>: DynamicProperty {
    private final class Cache {
        var revision: Int?
        weak var context: ModelContext?
        var result: [Element] = []
        var error: (any Error)?
    }

    @Environment(\.modelContext) public var modelContext: ModelContext
    private let descriptor: FetchDescriptor<Element>
    private let cache = Cache()

    public var wrappedValue: Result {
        fetch()
        return cache.result as! Result
    }

    public var fetchError: (any Error)? {
        fetch()
        return cache.error
    }

    private func fetch() {
        let context = modelContext
        let revision = context.observe(
            Schema._entityName(Element.self), dependsOnValues: descriptor.predicate != nil || !descriptor.sortBy.isEmpty
        )
        guard cache.revision != revision || cache.context !== context else { return }
        cache.revision = revision
        cache.context = context
        do {
            cache.result = try context.fetch(descriptor)
            cache.error = nil
        } catch {
            cache.result = []
            cache.error = error
            report("@Query failed: \(error)")
        }
    }

    public init(_ descriptor: FetchDescriptor<Element>, transaction: Transaction? = nil) where Result == [Element] {
        self.descriptor = descriptor
    }

    public init(_ descriptor: FetchDescriptor<Element>, animation: Animation) where Result == [Element] {
        self.descriptor = descriptor
    }

    public init() where Result == [Element] { self.init(FetchDescriptor()) }
    public init(animation: Animation) where Result == [Element] { self.init(FetchDescriptor()) }

    public init(
        filter: Predicate<Element>? = nil, sort descriptors: [SortDescriptor<Element>] = [], transaction: Transaction? = nil
    ) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: descriptors))
    }

    public init(
        filter: Predicate<Element>? = nil, sort descriptors: [SortDescriptor<Element>] = [], animation: Animation
    ) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: descriptors))
    }

    public init<Value: Comparable>(
        filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value>, order: SortOrder = .forward,
        transaction: Transaction? = nil
    ) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(sendable(keyPath), order: order)]))
    }

    public init<Value: Comparable>(
        filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value>, order: SortOrder = .forward,
        animation: Animation
    ) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(sendable(keyPath), order: order)]))
    }

    public init<Value: Comparable>(
        filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value?>, order: SortOrder = .forward,
        transaction: Transaction? = nil
    ) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(sendable(keyPath), order: order)]))
    }

    public init<Value: Comparable>(
        filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value?>, order: SortOrder = .forward,
        animation: Animation
    ) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(sendable(keyPath), order: order)]))
    }
}

/// SwiftData's `sort:` takes any key path; Foundation's descriptor asks for a sendable one, which
/// every key path to a model's property is.
private func sendable<Root, Value>(_ keyPath: KeyPath<Root, Value>) -> any KeyPath<Root, Value> & Sendable {
    unsafeBitCast(keyPath, to: (any KeyPath<Root, Value> & Sendable).self)
}

// MARK: - .modelContainer

/// Opens the container once, however often the view or scene around it is made again.
@MainActor
private enum OpenContainers {
    private struct Key: Hashable {
        let types: [ObjectIdentifier]
        let inMemory: Bool
    }

    private static var containers: [Key: ModelContainer] = [:]

    static func container(
        for types: [any PersistentModel.Type], inMemory: Bool, autosaves: Bool,
        onSetup: (Swift.Result<ModelContainer, any Error>) -> Void
    ) -> ModelContainer? {
        let key = Key(types: types.map { ObjectIdentifier($0) }, inMemory: inMemory)
        if let container = containers[key] { return container }
        do {
            let container = try ModelContainer(
                for: Schema(types), configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
            containers[key] = container
            container.mainContext.autosaveEnabled = autosaves
            onSetup(.success(container))
            return container
        } catch {
            report("could not open the model container: \(error)")
            onSetup(.failure(error))
            return nil
        }
    }
}

public struct _ModelContainerView<Content: View>: View {
    let content: Content
    let open: @MainActor () -> ModelContainer?

    public var body: some View {
        content.environment(\.modelContext, open()?.mainContext ?? ModelContextKey.defaultValue)
    }
}

extension View {
    public func modelContext(_ modelContext: ModelContext) -> some View {
        environment(\.modelContext, modelContext)
    }

    public func modelContainer(_ container: ModelContainer) -> some View {
        environment(\.modelContext, container.mainContext)
    }

    public func modelContainer(
        for modelTypes: [any PersistentModel.Type], inMemory: Bool = false, isAutosaveEnabled: Bool = true,
        isUndoEnabled: Bool = false,
        onSetup: @escaping (Swift.Result<ModelContainer, any Error>) -> Void = { _ in }
    ) -> some View {
        _ModelContainerView(content: self) {
            OpenContainers.container(for: modelTypes, inMemory: inMemory, autosaves: isAutosaveEnabled, onSetup: onSetup)
        }
    }

    public func modelContainer(
        for modelType: any PersistentModel.Type, inMemory: Bool = false, isAutosaveEnabled: Bool = true,
        isUndoEnabled: Bool = false,
        onSetup: @escaping (Swift.Result<ModelContainer, any Error>) -> Void = { _ in }
    ) -> some View {
        modelContainer(
            for: [modelType], inMemory: inMemory, isAutosaveEnabled: isAutosaveEnabled, isUndoEnabled: isUndoEnabled,
            onSetup: onSetup
        )
    }
}

extension Scene {
    public func modelContext(_ modelContext: ModelContext) -> some Scene {
        environment(\.modelContext, modelContext)
    }

    public func modelContainer(_ container: ModelContainer) -> some Scene {
        environment(\.modelContext, container.mainContext)
    }

    public func modelContainer(
        for modelTypes: [any PersistentModel.Type], inMemory: Bool = false, isAutosaveEnabled: Bool = true,
        isUndoEnabled: Bool = false,
        onSetup: @escaping (Swift.Result<ModelContainer, any Error>) -> Void = { _ in }
    ) -> some Scene {
        _EnvironmentScene(content: self) { environment in
            let container = OpenContainers.container(
                for: modelTypes, inMemory: inMemory, autosaves: isAutosaveEnabled, onSetup: onSetup
            )
            if let container { environment.modelContext = container.mainContext }
        }
    }

    public func modelContainer(
        for modelType: any PersistentModel.Type, inMemory: Bool = false, isAutosaveEnabled: Bool = true,
        isUndoEnabled: Bool = false,
        onSetup: @escaping (Swift.Result<ModelContainer, any Error>) -> Void = { _ in }
    ) -> some Scene {
        modelContainer(
            for: [modelType], inMemory: inMemory, isAutosaveEnabled: isAutosaveEnabled, isUndoEnabled: isUndoEnabled,
            onSetup: onSetup
        )
    }
}
