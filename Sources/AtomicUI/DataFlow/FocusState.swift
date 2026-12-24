import AtomicCore
import AtomicGraph

/// A property wrapper type that can read and write a value that SwiftUI updates as the system focus changes (`SwiftUI.FocusState`).
@propertyWrapper
public struct FocusState<Value>: DynamicProperty {
    /// A binding to the focus state.
    public struct Binding: Sendable {
        private let get: @Sendable () -> Value
        private let set: @Sendable (Value) -> Void
        /// Which state it is of, and how many times that was written.
        fileprivate var state: (id: ObjectIdentifier, writes: @Sendable () -> Int)?

        public init(get: @escaping @Sendable () -> Value, set: @escaping @Sendable (Value) -> Void) {
            self.get = get
            self.set = set
        }

        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }
    }

    /// The value itself, which can be read back as soon as it is written. Only used on the main thread.
    private final class Box: ComparedByContent, @unchecked Sendable {
        var value: Value
        /// Whether it is the one a place in the view tree keeps, and not one made to begin with.
        var isKept = false
        var comparedContent: Any? { isKept ? ObjectIdentifier(self) : nil }
        var writes = 0
        init(_ value: Value) { self.value = value }
    }

    /// Lets the `@Sendable` accessors of `Binding` reach the state.
    private struct Unchecked: @unchecked Sendable {
        let box: Box
        let writes: State<Int>

        var value: Value {
            get {
                // Reading it is what makes a view follow the changes.
                _ = writes.wrappedValue
                return box.value
            }
            nonmutating set {
                box.value = newValue
                box.writes += 1
                writes.wrappedValue = box.writes
            }
        }
    }

    /// Both are state, so that they are kept across renders.
    @State private var box: Box
    @State private var writes = 0

    public init() where Value == Bool {
        self._box = State(wrappedValue: Box(false))
    }

    public init<T>() where Value == T?, T: Hashable {
        self._box = State(wrappedValue: Box(nil))
    }

    private var storage: Unchecked {
        let box = box
        box.isKept = true
        return Unchecked(box: box, writes: _writes)
    }

    public var wrappedValue: Value {
        get { storage.value }
        nonmutating set { storage.value = newValue }
    }

    public var projectedValue: Binding {
        let storage = storage
        var binding = Binding(
            get: { storage.value },
            set: { storage.value = $0 }
        )
        binding.state = (ObjectIdentifier(storage.box), { storage.box.writes })
        return binding
    }
}

nonisolated extension View {
    /// Modifies this view by binding its focus state to the given state value.
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View {
        _focusRequest(get: { condition.wrappedValue }, set: { condition.wrappedValue = $0 })
    }

    /// Modifies this view by binding its focus state to the given state value when matching equals.
    public func focused<Value: Hashable>(_ binding: FocusState<Value?>.Binding, equals value: Value) -> some View {
        _focusRequest(get: { binding.wrappedValue == value }, set: { focused in
            if focused {
                binding.wrappedValue = value
            } else if binding.wrappedValue == value {
                binding.wrappedValue = nil
            }
        }, state: binding.state.map { state in
            _SharedFocus(id: state.id, hasValue: { binding.wrappedValue != nil }, version: state.writes) { binding.wrappedValue = nil }
        })
    }
}
