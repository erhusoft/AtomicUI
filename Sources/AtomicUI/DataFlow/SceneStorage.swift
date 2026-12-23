import Foundation
import AtomicCore
import Observation

/// The values the views of a window keep in it while it is open.
@Observable final class _SceneStorageValues: @unchecked Sendable {
    /// The one of the views that are in no window of a scene.
    static let shared = _SceneStorageValues()
    var values: [String: Any] = [:]
}

private struct SceneStorageKey: EnvironmentKey {
    static var defaultValue: _SceneStorageValues { .shared }
}

extension EnvironmentValues {
    var _sceneStorage: _SceneStorageValues {
        get { self[SceneStorageKey.self] }
        set { self[SceneStorageKey.self] = newValue }
    }
}

/// A property wrapper type that reads and writes to the storage of the containing scene (`SwiftUI.SceneStorage`). Each
/// window has its own, which lasts as long as the window.
@propertyWrapper
public struct SceneStorage<Value>: DynamicProperty {
    @Environment(\._sceneStorage) private var storage
    private let key: String
    private let defaultValue: Value
    private let coding: _StorageCoding<Value>

    init(_ key: String, _ defaultValue: Value, _ coding: _StorageCoding<Value>) {
        self.key = key
        self.defaultValue = defaultValue
        self.coding = coding
    }

    public var wrappedValue: Value {
        get { storage.values[key].flatMap(coding.read) ?? defaultValue }
        nonmutating set { storage.values[key] = coding.write(newValue) }
    }

    public var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.wrappedValue = $0 })
    }
}

extension SceneStorage {
    public init(wrappedValue: Value, _ key: String) where Value == Bool { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value == Int { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value == Double { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value == String { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value == Date { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value == Data { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value == URL { self.init(key, wrappedValue, .plain) }
    public init(wrappedValue: Value, _ key: String) where Value: RawRepresentable, Value.RawValue == Int { self.init(key, wrappedValue, .raw) }
    public init(wrappedValue: Value, _ key: String) where Value: RawRepresentable, Value.RawValue == String { self.init(key, wrappedValue, .raw) }
}

extension SceneStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String) where Value == Bool? { self.init(key, nil, .optional(.plain)) }
    public init(_ key: String) where Value == Int? { self.init(key, nil, .optional(.plain)) }
    public init(_ key: String) where Value == Double? { self.init(key, nil, .optional(.plain)) }
    public init(_ key: String) where Value == String? { self.init(key, nil, .optional(.plain)) }
    public init(_ key: String) where Value == Date? { self.init(key, nil, .optional(.plain)) }
    public init(_ key: String) where Value == Data? { self.init(key, nil, .optional(.plain)) }
    public init(_ key: String) where Value == URL? { self.init(key, nil, .optional(.plain)) }
    public init<R: RawRepresentable>(_ key: String) where Value == R?, R.RawValue == String { self.init(key, nil, .optional(.raw)) }
    public init<R: RawRepresentable>(_ key: String) where Value == R?, R.RawValue == Int { self.init(key, nil, .optional(.raw)) }
}

extension SceneStorage {
    /// Keeps what the person chose about the tabs of a window (`SwiftUI.SceneStorage.init(wrappedValue:_:store:)`).
    public init(wrappedValue: Value = TabViewCustomization(), _ key: String, store: UserDefaults? = nil)
    where Value == TabViewCustomization {
        self.init(key, wrappedValue, .coded)
    }

    /// Keeps what the person chose about the columns of a table.
    public init<RowValue: Identifiable>(wrappedValue: Value = TableColumnCustomization<RowValue>(), _ key: String)
    where Value == TableColumnCustomization<RowValue> {
        self.init(key, wrappedValue, .coded)
    }
}
