// TipKit for platforms without it: tips with rules, events, parameters and actions, kept with the
// app's preferences. iCloud, App Groups and the UIKit classes aren't covered.

import Foundation
@_exported import TepCore

public enum Tips: Sendable {}

public protocol Tip: Identifiable, Sendable {
    var id: String { get }
    var title: Text { get }
    var message: Text? { get }
    var image: Image? { get }
    @Tips.ActionBuilder var actions: [Action] { get }
    @Tips.RuleBuilder var rules: [Rule] { get }
    @Tips.OptionsBuilder var options: [any TipOption] { get }
}

public extension Tip {
    typealias Status = Tips.Status
    typealias InvalidationReason = Tips.InvalidationReason
    typealias Action = Tips.Action
    typealias Rule = Tips.Rule
    typealias Event = Tips.Event
    typealias Option = TipOption
    typealias IgnoresDisplayFrequency = Tips.IgnoresDisplayFrequency
    typealias MaxDisplayCount = Tips.MaxDisplayCount
    typealias MaxDisplayDuration = Tips.MaxDisplayDuration

    var id: String { String(describing: Self.self) }
    var message: Text? { nil }
    var image: Image? { nil }
    var actions: [Action] { [] }
    var rules: [Rule] { [] }
    var options: [any TipOption] { [] }

    var status: Status { TipStore.shared.status(of: self) }
    var shouldDisplay: Bool { status == .available }

    var statusUpdates: AsyncStream<Status> { TipStore.shared.updates { status } }
    var shouldDisplayUpdates: AsyncMapSequence<AsyncStream<Status>, Bool> { statusUpdates.map { $0 == .available } }

    /// Puts the tip away for good.
    func invalidate(reason: InvalidationReason) { TipStore.shared.invalidate(id, reason) }
    /// As if it had never been shown or put away.
    func resetEligibility() async { TipStore.shared.change { $0.tips[id] = nil } }
}

public struct AnyTip: Tip {
    let base: any Tip

    public init(_ tip: some Tip) { base = (tip as? AnyTip)?.base ?? tip }
    public init(erasing tip: some Tip) { self.init(tip) }

    public var id: String { base.id }
    public var title: Text { base.title }
    public var message: Text? { base.message }
    public var image: Image? { base.image }
    public var actions: [Action] { base.actions }
    public var rules: [Rule] { base.rules }
    public var options: [any TipOption] { base.options }
}

public protocol TipOption: Sendable {}

public extension Tips {
    enum Status: Hashable, Sendable {
        case pending, available
        case invalidated(InvalidationReason)
    }

    enum InvalidationReason: String, Hashable, Codable, Sendable {
        case actionPerformed, displayCountExceeded, displayDurationExceeded, tipClosed
    }

    struct IgnoresDisplayFrequency: TipOption {
        let value: Bool
        public init(_ ignoresDisplayFrequency: Bool) { value = ignoresDisplayFrequency }
    }

    struct MaxDisplayCount: TipOption {
        let value: Int
        public init(_ maxDisplayCount: Int) { value = maxDisplayCount }
    }

    /// In seconds, over all the times that the tip is shown.
    struct MaxDisplayDuration: TipOption {
        let value: TimeInterval
        public init(_ maxDisplayDuration: TimeInterval) { value = maxDisplayDuration }
    }

    struct Action: Identifiable, Sendable {
        public let id: String
        public internal(set) var index: Int?
        public let label: @Sendable () -> Text
        public let handler: @MainActor @Sendable () -> Void

        public init(id: String? = nil, perform handler: @escaping @MainActor @Sendable () -> Void = {}, _ label: @escaping @Sendable () -> Text) {
            self.id = id ?? UUID().uuidString
            self.label = label
            self.handler = handler
        }

        public init(id: String? = nil, title: some StringProtocol, perform handler: @escaping @MainActor @Sendable () -> Void = {}) {
            let title = String(title)
            self.init(id: id ?? title, perform: handler) { Text(verbatim: title) }
        }
    }

    @resultBuilder
    struct ActionBuilder: Sendable {
        public static func buildExpression(_ element: Action) -> [Action] { [element] }
        public static func buildExpression(_ component: [Action]) -> [Action] { component }
        public static func buildBlock(_ components: [Action]...) -> [Action] { components.flatMap { $0 } }
        public static func buildArray(_ components: [[Action]]) -> [Action] { components.flatMap { $0 } }
        public static func buildEither(first component: [Action]) -> [Action] { component }
        public static func buildEither(second component: [Action]) -> [Action] { component }
        public static func buildLimitedAvailability(_ component: [Action]) -> [Action] { component }
        public static func buildOptional(_ component: [Action]?) -> [Action] { component ?? [] }
        public static func buildFinalResult(_ component: [Action]) -> [Action] {
            component.enumerated().map { index, action in
                var action = action
                action.index = index
                return action
            }
        }
    }

    @resultBuilder
    struct RuleBuilder: Sendable {
        public static func buildExpression(_ child: Rule) -> [Rule] { [child] }
        public static func buildExpression(_ child: [Rule]) -> [Rule] { child }
        public static func buildBlock(_ components: [Rule]...) -> [Rule] { components.flatMap { $0 } }
        public static func buildEither(first: [Rule]) -> [Rule] { first }
        public static func buildEither(second: [Rule]) -> [Rule] { second }
        public static func buildOptional(_ component: [Rule]?) -> [Rule] { component ?? [] }
        public static func buildLimitedAvailability(_ component: [Rule]) -> [Rule] { component }
    }

    @resultBuilder
    struct OptionsBuilder: Sendable {
        public static func buildExpression(_ child: any TipOption) -> [any TipOption] { [child] }
        public static func buildExpression(_ child: [any TipOption]) -> [any TipOption] { child }
        public static func buildBlock(_ components: [any TipOption]...) -> [any TipOption] { components.flatMap { $0 } }
        public static func buildEither(first: [any TipOption]) -> [any TipOption] { first }
        public static func buildEither(second: [any TipOption]) -> [any TipOption] { second }
        public static func buildOptional(_ component: [any TipOption]?) -> [any TipOption] { component ?? [] }
        public static func buildLimitedAvailability(_ component: [any TipOption]) -> [any TipOption] { component }
    }

    @resultBuilder
    struct GroupBuilder: Sendable {
        public static func buildExpression(_ tip: any Tip) -> [any Tip] { [tip] }
        public static func buildExpression(_ tips: [any Tip]) -> [any Tip] { tips }
        public static func buildBlock(_ components: [any Tip]...) -> [any Tip] { components.flatMap { $0 } }
        public static func buildArray(_ components: [[any Tip]]) -> [any Tip] { components.flatMap { $0 } }
        public static func buildEither(first: [any Tip]) -> [any Tip] { first }
        public static func buildEither(second: [any Tip]) -> [any Tip] { second }
        public static func buildOptional(_ component: [any Tip]?) -> [any Tip] { component ?? [] }
    }
}

/// Tips of which one is shown at a time.
public final class TipGroup: Sendable {
    public enum Priority: Hashable, Sendable {
        case firstAvailable
        /// Each once the ones before it have been put away.
        case ordered
    }

    private let priority: Priority
    private let tips: [any Tip]

    public init(_ priority: Priority = .firstAvailable, @Tips.GroupBuilder _ builder: () -> [any Tip]) {
        self.priority = priority
        tips = builder()
    }

    @MainActor public var currentTip: (any Tip)? { current }

    private var current: (any Tip)? {
        switch priority {
        case .firstAvailable: return tips.first { $0.shouldDisplay }
        case .ordered:
            let next = tips.first { if case .invalidated = $0.status { false } else { true } }
            return next?.shouldDisplay == true ? next : nil
        }
    }

    public var currentTipUpdates: AsyncStream<any Tip> {
        let ids = TipStore.shared.updates { self.current?.id ?? "" }
        return AsyncStream { continuation in
            let task = Task {
                for await id in ids {
                    if let tip = self.tips.first(where: { $0.id == id }) { continuation.yield(tip) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
