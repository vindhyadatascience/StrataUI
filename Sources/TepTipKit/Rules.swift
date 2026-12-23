// Events, parameters, and the rules that say when a tip can show.

import Foundation

public extension Tips {
    protocol RuleInput {
        associatedtype Value
        var _ruleValue: Value { get }
    }

    /// A condition of `#Rule`, checked again whenever an event or a parameter changes.
    struct Rule: @unchecked Sendable {
        public enum CompoundOperation: Hashable, Sendable { case disjunction, conjunction }

        let isMet: () -> Bool

        public init(_ operation: CompoundOperation, _ rules: [Rule]) {
            isMet = operation == .conjunction ? { rules.allSatisfy { $0.isMet() } } : { rules.contains { $0.isMet() } }
        }

        init(isMet: @escaping () -> Bool) { self.isMet = isMet }

        /// What `#Rule` becomes.
        public static func _of<each Input: RuleInput>(_ input: repeat each Input, when body: @escaping (repeat (each Input).Value) -> Bool) -> Rule {
            Rule { body(repeat (each input)._ruleValue) }
        }
    }

    struct EmptyDonation: Codable, Sendable {
        public init() {}
    }

    struct DonationTimeRange: Hashable, Codable, Sendable {
        let seconds: TimeInterval

        public static var minute: Self { .minutes(1) }
        public static var hour: Self { .hours(1) }
        public static var day: Self { .days(1) }
        public static var week: Self { .weeks(1) }
        public static func minutes(_ value: Int) -> Self { Self(seconds: Double(value) * 60) }
        public static func hours(_ value: Int) -> Self { .minutes(value * 60) }
        public static func days(_ value: Int) -> Self { .hours(value * 24) }
        public static func weeks(_ value: Int) -> Self { .days(value * 7) }
    }

    struct DonationLimit: Sendable {
        public let maximumCount: Int
        public let maximumAge: DonationTimeRange?

        public init(maximumCount: Int, maximumAge: DonationTimeRange? = nil) {
            self.maximumCount = maximumCount
            self.maximumAge = maximumAge
        }
    }

    /// Something that people do in the app. Without a limit, the last 1000 are kept.
    struct Event<DonationInfo: Codable & Sendable>: Identifiable, Sendable, RuleInput {
        @dynamicMemberLookup
        public struct Donation: Codable, Sendable {
            public let date: Date
            let info: DonationInfo

            public subscript<Value>(dynamicMember keyPath: KeyPath<DonationInfo, Value>) -> Value { info[keyPath: keyPath] }
        }

        public let id: String
        let limit: DonationLimit

        public init(id: String) where DonationInfo == EmptyDonation { self.init(id: id, donationLimit: DonationLimit(maximumCount: 1000)) }
        public init(id: String) { self.init(id: id, donationLimit: DonationLimit(maximumCount: 1000)) }
        public init(id: String, donationLimit: DonationLimit) where DonationInfo == EmptyDonation {
            self.id = id
            limit = donationLimit
        }
        public init(id: String, donationLimit: DonationLimit) {
            self.id = id
            limit = donationLimit
        }

        public var _ruleValue: Self { self }

        public var donations: [Donation] {
            TipStore.shared.read { $0.events[id] ?? [] }.compactMap { stored in
                TipStore.decoded(stored.info).map { Donation(date: stored.date, info: $0) }
            }
        }

        public func donate() async where DonationInfo == EmptyDonation { add(EmptyDonation()) }
        public func donate(_ donation: DonationInfo) async { add(donation) }

        public func sendDonation(_ completion: (@Sendable () -> Void)? = nil) where DonationInfo == EmptyDonation {
            sendDonation(EmptyDonation(), completion)
        }

        public func sendDonation(_ donation: DonationInfo, _ completion: (@Sendable () -> Void)? = nil) {
            add(donation)
            completion?()
        }

        public func deleteDonations() async throws { TipStore.shared.change { $0.events[id] = nil } }

        private func add(_ info: DonationInfo) {
            guard let info = TipStore.encoded(info) else { return }
            TipStore.shared.change {
                var all = $0.events[id] ?? []
                all.append(TipStore.Donation(date: Date(), info: info))
                if let age = limit.maximumAge { all.removeAll { $0.date < Date() - age.seconds } }
                $0.events[id] = Array(all.suffix(max(0, limit.maximumCount)))
            }
        }
    }

    struct ParameterOption: Equatable, Sendable {
        /// Forgotten when the app closes.
        public static var transient: ParameterOption { ParameterOption() }
    }

    /// What `@Parameter` keeps its value in, as `$name`.
    struct Parameter<Value: Codable & Sendable>: Identifiable, Sendable, RuleInput {
        public let id: String
        let initialValue: Value
        let isTransient: Bool

        public init(_ id: String, _ initialValue: Value, _ options: ParameterOption...) {
            self.id = id
            self.initialValue = initialValue
            isTransient = options.contains(.transient)
        }

        public var _ruleValue: Value { wrappedValue }

        public var wrappedValue: Value {
            get { TipStore.shared.read { $0.parameters[id] ?? $0.transient[id] }.flatMap(TipStore.decoded) ?? initialValue }
            nonmutating set {
                guard let data = TipStore.encoded(newValue), TipStore.shared.read({ $0.parameters[id] ?? $0.transient[id] }) != data else { return }
                TipStore.shared.change {
                    if isTransient { $0.transient[id] = data } else { $0.parameters[id] = data }
                }
            }
        }
    }
}

@attached(accessor, names: named(get), named(set))
@attached(peer, names: prefixed(`$`))
public macro Parameter(_ options: Tips.ParameterOption...) = #externalMacro(module: "TepPreviewMacros", type: "TipParameterMacro")

@freestanding(expression)
public macro Rule<each Input: Tips.RuleInput>(
    _ input: repeat each Input, _ body: (repeat (each Input).Value) -> Bool
) -> Tips.Rule = #externalMacro(module: "TepPreviewMacros", type: "TipRuleMacro")

public extension Sequence {
    func donatedWithin<DonationInfo>(_ timeRange: Tips.DonationTimeRange) -> [Element] where Element == Tips.Event<DonationInfo>.Donation {
        let start = Date() - timeRange.seconds
        return filter { $0.date >= start }
    }

    /// The donations with the most frequent value.
    func largestSubset<DonationInfo, Value: Hashable>(groupedBy keyPath: KeyPath<DonationInfo, Value>) -> [Element]
    where Element == Tips.Event<DonationInfo>.Donation {
        Dictionary(grouping: self) { $0.info[keyPath: keyPath] }.values.max { $0.count < $1.count } ?? []
    }

    func smallestSubset<DonationInfo, Value: Hashable>(groupedBy keyPath: KeyPath<DonationInfo, Value>) -> [Element]
    where Element == Tips.Event<DonationInfo>.Donation {
        Dictionary(grouping: self) { $0.info[keyPath: keyPath] }.values.min { $0.count < $1.count } ?? []
    }
}
