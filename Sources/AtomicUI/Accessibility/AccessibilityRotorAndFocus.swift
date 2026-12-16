import Foundation
import AtomicCore

/// A system-provided rotor for navigating specific types of accessible content (`SwiftUI.AccessibilitySystemRotor`).
public struct AccessibilitySystemRotor: Equatable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let heading = AccessibilitySystemRotor(rawValue: "heading")
    public static let link = AccessibilitySystemRotor(rawValue: "link")
    public static let landmark = AccessibilitySystemRotor(rawValue: "landmark")
    public static let boldText = AccessibilitySystemRotor(rawValue: "boldText")
    public static let italicText = AccessibilitySystemRotor(rawValue: "italicText")
    public static let underlineText = AccessibilitySystemRotor(rawValue: "underlineText")
    public static let misspelledWord = AccessibilitySystemRotor(rawValue: "misspelledWord")
    public static let image = AccessibilitySystemRotor(rawValue: "image")
    public static let table = AccessibilitySystemRotor(rawValue: "table")
    public static let list = AccessibilitySystemRotor(rawValue: "list")
    public static let formControl = AccessibilitySystemRotor(rawValue: "formControl")
    public static let visitedLink = AccessibilitySystemRotor(rawValue: "visitedLink")
    public static let nonVisitedLink = AccessibilitySystemRotor(rawValue: "nonVisitedLink")
}

/// A container of entries built by `AccessibilityRotorContentBuilder`.
public struct AccessibilityRotorContent<ID: Hashable>: _AccessibilityRotorContentProtocol {
    public var entries: [AccessibilityRotorEntry<ID>]

    public init(entries: [AccessibilityRotorEntry<ID>] = []) {
        self.entries = entries
    }
}

/// A result builder that creates the content of an accessibility rotor (`SwiftUI.AccessibilityRotorContentBuilder`).
@resultBuilder
public struct AccessibilityRotorContentBuilder {
    public static func buildBlock<ID: Hashable>(_ components: AccessibilityRotorEntry<ID>...) -> AccessibilityRotorContent<ID> {
        AccessibilityRotorContent(entries: components)
    }

    public static func buildBlock<ID: Hashable>(_ components: AccessibilityRotorContent<ID>...) -> AccessibilityRotorContent<ID> {
        AccessibilityRotorContent(entries: components.flatMap { $0.entries })
    }

    public static func buildOptional<ID: Hashable>(_ component: AccessibilityRotorEntry<ID>?) -> AccessibilityRotorContent<ID> {
        if let component = component {
            return AccessibilityRotorContent(entries: [component])
        }
        return AccessibilityRotorContent(entries: [])
    }

    public static func buildOptional<ID: Hashable>(_ component: AccessibilityRotorContent<ID>?) -> AccessibilityRotorContent<ID> {
        component ?? AccessibilityRotorContent(entries: [])
    }

    public static func buildEither<ID: Hashable>(first component: AccessibilityRotorEntry<ID>) -> AccessibilityRotorContent<ID> {
        AccessibilityRotorContent(entries: [component])
    }

    public static func buildEither<ID: Hashable>(second component: AccessibilityRotorEntry<ID>) -> AccessibilityRotorContent<ID> {
        AccessibilityRotorContent(entries: [component])
    }

    public static func buildEither<ID: Hashable>(first component: AccessibilityRotorContent<ID>) -> AccessibilityRotorContent<ID> {
        component
    }

    public static func buildEither<ID: Hashable>(second component: AccessibilityRotorContent<ID>) -> AccessibilityRotorContent<ID> {
        component
    }
}

/// A property wrapper type that can read and write an accessibility focus state (`SwiftUI.AccessibilityFocusState`).
@propertyWrapper
public struct AccessibilityFocusState<Value>: DynamicProperty {
    /// A binding to the accessibility focus state.
    public struct Binding: Sendable {
        private let get: @Sendable () -> Value
        private let set: @Sendable (Value) -> Void

        public init(get: @escaping @Sendable () -> Value, set: @escaping @Sendable (Value) -> Void) {
            self.get = get
            self.set = set
        }

        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }
    }

    private final class Box: @unchecked Sendable {
        var value: Value
        init(_ value: Value) { self.value = value }
    }
    private let box: Box

    public init() where Value == Bool {
        self.box = Box(false)
    }

    public init<T>() where Value == T?, T: Hashable {
        self.box = Box(nil)
    }

    public var wrappedValue: Value {
        get { box.value }
        nonmutating set { box.value = newValue }
    }

    public var projectedValue: Binding {
        let b = self.box
        return Binding(
            get: { b.value },
            set: { b.value = $0 }
        )
    }
}

extension View {
    /// Modifies this view by binding its accessibility focus state to the given condition.
    public func accessibilityFocused(_ condition: AccessibilityFocusState<Bool>.Binding) -> some View {
        self
    }

    /// Modifies this view by binding its accessibility focus state to the given binding when equal to the specified value.
    public func accessibilityFocused<Value: Hashable>(_ binding: AccessibilityFocusState<Value?>.Binding, equals value: Value) -> some View {
        self
    }

    /// Creates an accessibility rotor with system-defined behavior.
    public func accessibilityRotor<Content>(
        _ systemRotor: AccessibilitySystemRotor,
        @AccessibilityRotorContentBuilder entries: () -> Content
    ) -> some View {
        self
    }
}
