import Foundation

/// What says for itself whether it makes a view another one: a property wrapper whose value is kept
/// on the view's node, for example.
protocol _ComparedInput {
    @MainActor func isSameInput(as other: Self) -> Bool
}

/// Finds out whether two values of a type are the same as far as can be told without running
/// anything of the app but `==`. A `false` only costs time, so it is the answer to all doubts.
///
/// How a type is compared is found out once for each type, from its fields.
@MainActor
enum SameInputs {
    static func areSame<T>(_ first: T, _ second: T) -> Bool {
        withUnsafePointer(to: first) { first in
            withUnsafePointer(to: second) { second in
                comparison(of: T.self).areSame(UnsafeRawPointer(first), UnsafeRawPointer(second))
            }
        }
    }

    /// The same for values whose type isn't known.
    static func areSame(anything first: Any, _ second: Any) -> Bool {
        // By the type of what is in it: an `Any` made of a protocol's value in generic code holds that.
        let dynamicType: Any.Type = type(of: first)
        guard dynamicType == type(of: second) else { return false }
        func open<T>(_ type: T.Type) -> Bool {
            guard let first = first as? T, let second = second as? T else { return false }
            return areSame(first, second)
        }
        return _openExistential(dynamicType, do: open)
    }

    indirect enum Comparison {
        case never
        case nothing
        /// So many bytes.
        case bytes(Int)
        case closure(returnsNothing: Bool)
        case values((UnsafeRawPointer, UnsafeRawPointer) -> Bool)
        case fields([(offset: Int, comparison: Comparison)])

        @MainActor
        func areSame(_ first: UnsafeRawPointer, _ second: UnsafeRawPointer) -> Bool {
            switch self {
            case .never:
                return false
            case .nothing:
                return true
            case .bytes(let count):
                return memcmp(first, second, count) == 0
            case .closure(let returnsNothing):
                let word = MemoryLayout<UInt>.size
                guard memcmp(first, second, 2 * word) == 0 else { return false }
                let capturesNothing = first.load(fromByteOffset: word, as: UInt.self) == 0
                // An optimized closure that captures only a reference is that reference, so a new one
                // looks the same though what it returns has changed.
                return capturesNothing || returnsNothing
            case .values(let areSame):
                return areSame(first, second)
            case .fields(let fields):
                for field in fields where !field.comparison.areSame(first + field.offset, second + field.offset) {
                    return false
                }
                return true
            }
        }

        var isNever: Bool {
            if case .never = self { return true }
            return false
        }
    }

    private static var comparisons: [ObjectIdentifier: Comparison] = [:]

    static func comparison(of type: Any.Type) -> Comparison {
        if let known = comparisons[ObjectIdentifier(type)] { return known }
        let found = findComparison(of: type)
        comparisons[ObjectIdentifier(type)] = found
        return found
    }

    /// What generic types, or types that aren't generic, don't conform to.
    struct Missing: Hashable {
        let type: UnsafeRawPointer
        let conformance: ObjectIdentifier
    }

    private(set) static var missingConformances: Set<Missing> = []

    /// `type` as a `Conformance`, for example an `any Equatable.Type`, if it is one.
    ///
    /// To find out that a type does not conform, the runtime goes through every conformance in the
    /// program, and it does so again for each type made from the same generic one. The views of a large
    /// app are made of hundreds of those, so a no counts for all of them.
    /// Where only some are Equatable, they can be compared by their fields too.
    private static func conforming<Conformance>(_ type: Any.Type, _ conformance: Conformance.Type) -> Conformance? {
        guard let generic = genericType(of: type) else {
            let kind = unsafeBitCast(type, to: UnsafePointer<Int>.self).pointee
            // These conform to nothing that is asked for here, but a class can.
            return kind == Kind.function || kind == Kind.tuple || kind == Kind.existential ? nil : type as? Conformance
        }
        let missing = Missing(type: generic, conformance: ObjectIdentifier(conformance))
        if missingConformances.contains(missing) { return nil }
        if let found = type as? Conformance { return found }
        missingConformances.insert(missing)
        return nil
    }

    /// The runtime's description of a struct or enum, which all types made from a generic one share.
    static func genericType(of type: Any.Type) -> UnsafeRawPointer? {
        let metadata = unsafeBitCast(type, to: UnsafeRawPointer.self)
        let kind = metadata.load(as: Int.self)
        guard kind == Kind.struct || kind == Kind.enum || kind == Kind.optional else { return nil }
        return metadata.load(fromByteOffset: MemoryLayout<UInt>.size, as: UnsafeRawPointer.self)
    }

    /// The runtime's numbers for the kinds of types.
    private enum Kind {
        static let `struct` = 0x200, `enum` = 0x201, optional = 0x202
        static let opaque = 0x300, tuple = 0x301, function = 0x302, existential = 0x303
    }

    private static func findComparison(of type: Any.Type) -> Comparison {
        // An array of what has a == is quicker to compare with that.
        if let own = conforming(type, (any _ComparedInput.Type).self), !(type is any _ArrayInput.Type && type is any Equatable.Type) { return comparison(ofOwn: own) }
        // An app's own wrapper can read anything in its update().
        // Missing one would leave a view out of date, so each type is asked, as a wrapper can conform for some values only.
        if type is any DynamicProperty.Type { return .never }
        if type is AnyObject.Type { return .bytes(MemoryLayout<UInt>.size) }

        let metadata = unsafeBitCast(type, to: UnsafeRawPointer.self)
        let kind = metadata.load(as: Int.self)
        if kind == Kind.function {
            let word = MemoryLayout<UInt>.size
            // The convention: Swift's own closures are 0.
            guard metadata.load(fromByteOffset: word, as: UInt.self) >> 16 & 0xff == 0 else { return .never }
            return .closure(returnsNothing: metadata.load(fromByteOffset: 2 * word, as: Any.Type.self) == Void.self)
        }
        if let equatable = conforming(type, (any Equatable.Type).self) { return comparison(ofEquatable: equatable) }
        func open<T>(_ type: T.Type) -> (size: Int, isPlain: Bool) { (MemoryLayout<T>.size, _isPOD(type)) }
        let (size, isPlain) = _openExistential(type, do: open)
        switch kind {
        case Kind.struct:
            var fields: [(offset: Int, comparison: Comparison)] = []
            for index in 0..<fieldCount(type) {
                var field = FieldMetadata()
                let fieldType = fieldType(type, index: index, metadata: &field)
                field.free?(field.name)
                // The bytes of a weak reference are not those of a reference.
                guard field.isStrong else { return .never }
                let comparison = comparison(of: fieldType)
                if case .nothing = comparison { continue }
                if comparison.isNever { return .never }
                fields.append((fieldOffset(type, index: index), comparison))
            }
            if fields.isEmpty, fieldCount(type) == 0 { return size == 0 ? .nothing : isPlain ? .bytes(size) : .never }
            return fields.isEmpty ? .nothing : .fields(fields)
        case Kind.optional:
            if isPlain { return .bytes(size) }
            return (type as? any _OptionalInput.Type)?.comparison ?? .never
        case Kind.tuple:
            // The number of elements, their names, and the type and offset of each.
            let word = MemoryLayout<UInt>.size
            let elements = (0..<metadata.load(fromByteOffset: word, as: Int.self)).map { index in
                let element = metadata + (3 + 2 * index) * word
                // Off Apple's systems the offset has only 32 bits, and anything can be in the others.
                return (offset: Int(element.load(fromByteOffset: word, as: UInt32.self)), comparison: comparison(of: element.load(as: Any.Type.self)))
            }
            return elements.contains { $0.comparison.isNever } ? .never : .fields(elements)
        case Kind.existential:
            func openProtocol<T>(_ type: T.Type) -> Comparison { comparison(ofExistential: type) }
            return _openExistential(type, do: openProtocol)
        case Kind.opaque:
            // A reference, for example to the elements of an array.
            return isPlain || size == MemoryLayout<UInt>.size ? .bytes(size) : .never
        default:
            return isPlain ? .bytes(size) : .never
        }
    }

    /// Values of any type that conforms to a protocol: by what they are.
    private static func comparison<T>(ofExistential type: T.Type) -> Comparison {
        .values { first, second in
            areSame(anything: first.assumingMemoryBound(to: T.self).pointee, second.assumingMemoryBound(to: T.self).pointee)
        }
    }

    private static func comparison<T: _ComparedInput>(ofOwn type: T.Type) -> Comparison {
        .values { first, second in
            first.assumingMemoryBound(to: T.self).pointee.isSameInput(as: second.assumingMemoryBound(to: T.self).pointee)
        }
    }

    private static func comparison<T: Equatable>(ofEquatable type: T.Type) -> Comparison {
        .values { first, second in
            memcmp(first, second, MemoryLayout<T>.size) == 0
                || first.assumingMemoryBound(to: T.self).pointee == second.assumingMemoryBound(to: T.self).pointee
        }
    }
}

@MainActor
private protocol _OptionalInput {
    static var comparison: SameInputs.Comparison { get }
}

extension Optional: _OptionalInput {
    fileprivate static var comparison: SameInputs.Comparison {
        if Wrapped.self is AnyObject.Type { return .bytes(MemoryLayout<Self>.size) }
        // Also where nothing in it can be compared: there is often nothing in it.
        return .values { first, second in
            switch (first.assumingMemoryBound(to: Self.self).pointee, second.assumingMemoryBound(to: Self.self).pointee) {
            case (nil, nil): true
            case (let first?, let second?): SameInputs.areSame(first, second)
            default: false
            }
        }
    }
}

private protocol _ArrayInput {}

extension Array: _ArrayInput, _ComparedInput {
    func isSameInput(as other: Self) -> Bool {
        count == other.count && zip(self, other).allSatisfy { SameInputs.areSame($0, $1) }
    }
}

extension Dictionary: _ComparedInput {
    func isSameInput(as other: Self) -> Bool {
        count == other.count && allSatisfy { key, value in
            guard let otherValue = other[key] else { return false }
            return SameInputs.areSame(value, otherValue)
        }
    }
}

// MARK: - The fields of a type, from the Swift runtime

/// The runtime's `_FieldReflectionMetadata`.
private struct FieldMetadata {
    var name: UnsafePointer<CChar>?
    var free: (@convention(c) (UnsafePointer<CChar>?) -> Void)?
    var isStrong = false
    var isVar = false
}

@_silgen_name("swift_reflectionMirror_recursiveCount")
private func fieldCount(_: Any.Type) -> Int

@_silgen_name("swift_reflectionMirror_recursiveChildMetadata")
private func fieldType(_: Any.Type, index: Int, metadata: UnsafeMutablePointer<FieldMetadata>) -> Any.Type

@_silgen_name("swift_reflectionMirror_recursiveChildOffset")
private func fieldOffset(_: Any.Type, index: Int) -> Int

// MARK: - Property wrappers

// The values of these are on the view's node, which is evaluated when they change.
extension State: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension StateObject: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension FocusState: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension GestureState: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension Namespace: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension AccessibilityFocusState: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
// The environment is compared by itself.
extension Environment: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension EnvironmentObject: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { true }
}
extension ObservedObject: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { wrappedValue === other.wrappedValue }
}

// Who has read it is told of a change where it is from. Without knowing that, what it reads can have changed.
extension Binding: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { origin != nil && origin == other.origin }
}
extension EquatableView: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { content == other.content }
}

// MARK: - The environment

/// The values with a key and the objects of an environment.
struct _EnvironmentStorage: _ComparedInput {
    var values: [ObjectIdentifier: Any] = [:]
    var objects: [ObjectIdentifier: AnyObject] = [:]

    func isSameInput(as other: Self) -> Bool {
        guard values.count == other.values.count, objects.count == other.objects.count else { return false }
        for (key, object) in objects where other.objects[key] !== object { return false }
        for (key, value) in values {
            guard let otherValue = other.values[key],
                  SameInputs.areSame(anything: value, otherValue) else { return false }
        }
        return true
    }
}

extension EnvironmentValues {
    /// Whether nothing has been written to one of the two since they were the same one.
    @MainActor
    func isUnchanged(from other: EnvironmentValues) -> Bool {
        withUnsafeBytes(of: self) { first in
            withUnsafeBytes(of: other) { second in memcmp(first.baseAddress!, second.baseAddress!, first.count) == 0 }
        }
    }
}

extension ModifierContext {
    @MainActor
    func isSame(as other: ModifierContext) -> Bool {
        if storageIdentity == other.storageIdentity { return true }
        return SameInputs.areSame(values, other.values)
    }
}

/// What a view was evaluated with, to leave it alone while that stays the same, and what came of it.
@MainActor
final class _EvaluatedInputs<V: View> {
    let view: V
    let body: V.Body
    /// What was around it when it was last shown.
    var modifiers: ModifierContext
    /// Its properties that get the environment.
    let properties: [any EnvironmentPropertyInstallable]
    /// Whether the values that the body read from the environment still are the same.
    let reads: [@MainActor () -> Bool]

    init(
        view: V, body: V.Body, modifiers: ModifierContext, properties: [any EnvironmentPropertyInstallable], reads: [@MainActor () -> Bool]
    ) {
        (self.view, self.body, self.modifiers, self.properties, self.reads) = (view, body, modifiers, properties, reads)
    }

    /// Gives the environment to the view. False if the body would be another one with it.
    func follow(_ environment: EnvironmentValues) -> Bool {
        let wasRead = WindowSize.wasRead
        defer { WindowSize.wasRead = wasRead }
        return properties.allSatisfy { $0.follow(environment) } && reads.allSatisfy { $0() }
    }
}
