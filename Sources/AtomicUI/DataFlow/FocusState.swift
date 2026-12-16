import AtomicCore

/// A property wrapper type that can read and write a value that SwiftUI updates as the system focus changes (`SwiftUI.FocusState`).
@propertyWrapper
public struct FocusState<Value>: DynamicProperty {
    /// A binding to the focus state.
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
    /// Modifies this view by binding its focus state to the given state value.
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View {
        self
    }

    /// Modifies this view by binding its focus state to the given state value when matching equals.
    public func focused<Value: Hashable>(_ binding: FocusState<Value?>.Binding, equals value: Value) -> some View {
        self
    }
}
