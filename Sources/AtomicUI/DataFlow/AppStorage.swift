import Foundation
import AtomicCore

/// A property wrapper type that reflects a value from user defaults and invalidates a view on a change in value (`SwiftUI.AppStorage`).
@propertyWrapper
public struct AppStorage<Value>: DynamicProperty {
    private let key: String
    private let defaultValue: Value
    private let store: UserDefaults

    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.key = key
        self.defaultValue = wrappedValue
        self.store = store ?? .standard
    }

    public var wrappedValue: Value {
        get {
            if let obj = store.object(forKey: key) as? Value {
                return obj
            }
            return defaultValue
        }
        nonmutating set {
            store.set(newValue, forKey: key)
        }
    }

    public var projectedValue: Binding<Value> {
        Binding(
            get: { self.wrappedValue },
            set: { self.wrappedValue = $0 }
        )
    }
}
