import Foundation
import AtomicCore
import Observation

/// A key of a store of defaults, which tells the views that read it when it changes, whoever changes it.
private final class DefaultsCell: Observable, @unchecked Sendable {
    let store: UserDefaults
    let key: String
    private let registrar = ObservationRegistrar()
    private var last: NSObject?
    private var token: (any NSObjectProtocol)?
    private var revision: Int { 0 }

    init(store: UserDefaults, key: String) {
        self.store = store
        self.key = key
        last = store.object(forKey: key) as? NSObject
        token = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: store, queue: nil
        ) { [weak self] _ in
            self?.noteChange()
        }
    }

    private func noteChange() {
        if Thread.isMainThread { check() } else { DispatchQueue.main.async { self.check() } }
    }

    /// The object under the key, noting that whoever reads it depends on it.
    var object: Any? {
        registrar.access(self, keyPath: \.revision)
        return store.object(forKey: key)
    }

    func set(_ write: () -> Void) {
        write()
        noteChange()
    }

    private func check() {
        let now = store.object(forKey: key) as? NSObject
        guard now != last else { return }
        registrar.withMutation(of: self, keyPath: \.revision) { last = now }
    }
}

private final class DefaultsCells: @unchecked Sendable {
    static let shared = DefaultsCells()
    private let lock = NSLock()
    private var cells: [ObjectIdentifier: [String: DefaultsCell]] = [:]

    func cell(_ store: UserDefaults, _ key: String) -> DefaultsCell {
        lock.lock()
        defer { lock.unlock() }
        if let cell = cells[ObjectIdentifier(store)]?[key] { return cell }
        // The cell keeps its store, so that no other takes its place.
        let cell = DefaultsCell(store: store, key: key)
        cells[ObjectIdentifier(store), default: [:]][key] = cell
        return cell
    }
}

/// How a type of value is kept in a store.
struct _StorageCoding<Value> {
    let read: (Any) -> Value?
    let write: (Value) -> Any?

    /// The types a store keeps as they are.
    static var plain: Self { Self(read: { $0 as? Value }, write: { $0 }) }

    static func optional<Wrapped>(_ base: _StorageCoding<Wrapped>) -> Self where Value == Wrapped? {
        Self(read: { base.read($0).map(Optional.some) }, write: { $0.flatMap(base.write) })
    }
}

extension _StorageCoding where Value: RawRepresentable {
    static var raw: Self {
        Self(read: { ($0 as? Value.RawValue).flatMap(Value.init(rawValue:)) }, write: { $0.rawValue })
    }
}

extension _StorageCoding where Value: Codable {
    /// What a store keeps as its bytes.
    static var coded: Self {
        Self(read: { ($0 as? Data).flatMap { try? PropertyListDecoder().decode(Value.self, from: $0) } },
             write: { try? PropertyListEncoder().encode($0) })
    }
}

extension _StorageCoding where Value == URL {
    /// As `UserDefaults` keeps a URL: its text, or its archived bytes.
    static var url: Self {
        Self(read: { object in
            if let url = object as? URL { return url }
            if let text = object as? String { return URL(string: text) }
            return (object as? Data).flatMap {
                try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSURL.self, from: $0) as URL?
            }
        }, write: { try? NSKeyedArchiver.archivedData(withRootObject: $0 as NSURL, requiringSecureCoding: true) })
    }
}

private struct DefaultAppStorageKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue = UserDefaults.standard
}

extension EnvironmentValues {
    var _defaultAppStorage: UserDefaults {
        get { self[DefaultAppStorageKey.self] }
        set { self[DefaultAppStorageKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Where `@AppStorage` keeps its values within this view (`SwiftUI.View.defaultAppStorage(_:)`).
    nonisolated public func defaultAppStorage(_ store: UserDefaults) -> some View {
        environment(\._defaultAppStorage, store)
    }
}

/// A property wrapper type that reflects a value from `UserDefaults` and invalidates a view on a change in value in that
/// store (`SwiftUI.AppStorage`).
@propertyWrapper
public struct AppStorage<Value>: DynamicProperty {
    @Environment(\._defaultAppStorage) private var defaultStore
    private let key: String
    private let defaultValue: Value
    private let store: UserDefaults?
    private let coding: _StorageCoding<Value>

    init(_ key: String, _ defaultValue: Value, _ store: UserDefaults?, _ coding: _StorageCoding<Value>) {
        self.key = key
        self.defaultValue = defaultValue
        self.store = store
        self.coding = coding
    }

    private var cell: DefaultsCell { DefaultsCells.shared.cell(store ?? defaultStore, key) }

    public var wrappedValue: Value {
        get { cell.object.flatMap(coding.read) ?? defaultValue }
        nonmutating set {
            let cell = cell
            cell.set {
                if let object = coding.write(newValue) {
                    cell.store.set(object, forKey: key)
                } else {
                    cell.store.removeObject(forKey: key)
                }
            }
        }
    }

    public var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.wrappedValue = $0 })
    }
}

extension AppStorage {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Bool { self.init(key, wrappedValue, store, .plain) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Int { self.init(key, wrappedValue, store, .plain) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Double { self.init(key, wrappedValue, store, .plain) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == String { self.init(key, wrappedValue, store, .plain) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Date { self.init(key, wrappedValue, store, .plain) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Data { self.init(key, wrappedValue, store, .plain) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == URL { self.init(key, wrappedValue, store, .url) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == Int { self.init(key, wrappedValue, store, .raw) }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == String { self.init(key, wrappedValue, store, .raw) }
}

extension AppStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String, store: UserDefaults? = nil) where Value == Bool? { self.init(key, nil, store, .optional(.plain)) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Int? { self.init(key, nil, store, .optional(.plain)) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Double? { self.init(key, nil, store, .optional(.plain)) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == String? { self.init(key, nil, store, .optional(.plain)) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Date? { self.init(key, nil, store, .optional(.plain)) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Data? { self.init(key, nil, store, .optional(.plain)) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == URL? { self.init(key, nil, store, .optional(.url)) }
    public init<R: RawRepresentable>(_ key: String, store: UserDefaults? = nil) where Value == R?, R.RawValue == String { self.init(key, nil, store, .optional(.raw)) }
    public init<R: RawRepresentable>(_ key: String, store: UserDefaults? = nil) where Value == R?, R.RawValue == Int { self.init(key, nil, store, .optional(.raw)) }
}
