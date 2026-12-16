import Foundation
import AtomicCore

private final class GlobalSceneStorageBox: @unchecked Sendable {
    static let shared = GlobalSceneStorageBox()
    var values: [String: Any] = [:]
}

/// A property wrapper type that reads and writes to the persistence of the containing scene (`SwiftUI.SceneStorage`).
@propertyWrapper
public struct SceneStorage<Value>: DynamicProperty {
    private let key: String
    private let defaultValue: Value

    public init(wrappedValue: Value, _ key: String) {
        self.key = key
        self.defaultValue = wrappedValue
    }

    public var wrappedValue: Value {
        get {
            if let obj = GlobalSceneStorageBox.shared.values[key] as? Value {
                return obj
            }
            return defaultValue
        }
        nonmutating set {
            GlobalSceneStorageBox.shared.values[key] = newValue
        }
    }

    public var projectedValue: Binding<Value> {
        Binding(
            get: { self.wrappedValue },
            set: { self.wrappedValue = $0 }
        )
    }
}
