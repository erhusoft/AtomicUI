import Foundation
import AtomicCore

// MARK: - FocusedValueKey and FocusedValues

/// A key for accessing focused values in the environment (`SwiftUI.FocusedValueKey`).
public protocol FocusedValueKey {
    associatedtype Value
}

/// A collection of values associated with the current focus hierarchy (`SwiftUI.FocusedValues`).
public struct FocusedValues: @unchecked Sendable {
    private var storage: [ObjectIdentifier: Any] = [:]

    public init() {}

    public subscript<Key: FocusedValueKey>(key: Key.Type) -> Key.Value? {
        get {
            storage[ObjectIdentifier(key)] as? Key.Value
        }
        set {
            storage[ObjectIdentifier(key)] = newValue
        }
    }

    func object<T: AnyObject>(_ type: T.Type) -> T? { storage[ObjectIdentifier(type)] as? T }

    mutating func setObject<T: AnyObject>(_ object: T?) { storage[ObjectIdentifier(T.self)] = object }
}

// MARK: - ImmersionStyle Protocol & Implementations

/// A style that determines how an immersive space interacts with surrounding passthrough (`SwiftUI.ImmersionStyle`).
public protocol ImmersionStyle: Sendable {}

/// Automatic immersion style conforming to ImmersionStyle
extension AutomaticImmersionStyle: ImmersionStyle {}

/// Mixed immersion style combining virtual content and real world passthrough (`SwiftUI.MixedImmersionStyle`).
public struct MixedImmersionStyle: ImmersionStyle, Sendable, Equatable {
    public init() {}
}

/// Full immersion style covering the entire field of view (`SwiftUI.FullImmersionStyle`).
public struct FullImmersionStyle: ImmersionStyle, Sendable, Equatable {
    public init() {}
}

/// Progressive immersion style allowing smooth transition from portal to immersion (`SwiftUI.ProgressiveImmersionStyle`).
public struct ProgressiveImmersionStyle: ImmersionStyle, Sendable, Equatable {
    public init() {}
}

extension ImmersionStyle where Self == AutomaticImmersionStyle {
    public static var automatic: AutomaticImmersionStyle { AutomaticImmersionStyle() }
}

extension ImmersionStyle where Self == MixedImmersionStyle {
    public static var mixed: MixedImmersionStyle { MixedImmersionStyle() }
}

extension ImmersionStyle where Self == FullImmersionStyle {
    public static var full: FullImmersionStyle { FullImmersionStyle() }
}

extension ImmersionStyle where Self == ProgressiveImmersionStyle {
    public static var progressive: ProgressiveImmersionStyle { ProgressiveImmersionStyle() }
}

// MARK: - ImmersiveSpace Scene & Actions

/// A scene that presents content in an unbounded 3D immersive space (`SwiftUI.ImmersiveSpace`).
public struct ImmersiveSpace<Content: View>: Scene {
    public let id: String
    public let content: Content

    public init(id: String, @ViewBuilder content: () -> Content) {
        self.id = id
        self.content = content()
    }

    public var body: some Scene {
        self
    }
}

/// An action that opens an immersive space (`SwiftUI.OpenImmersiveSpaceAction`).
public struct OpenImmersiveSpaceAction: Sendable {
    public init() {}

    @discardableResult
    public func callAsFunction(id: String) async -> Bool {
        return true
    }
}

/// An action that dismisses an active immersive space (`SwiftUI.DismissImmersiveSpaceAction`).
public struct DismissImmersiveSpaceAction: Sendable {
    public init() {}

    public func callAsFunction() async {}
}

// MARK: - Document System Types

/// An action that creates a new document (`SwiftUI.NewDocumentAction`).
public struct NewDocumentAction: Sendable {
    private let handler: (@Sendable () -> Void)?

    public init() {
        self.handler = nil
    }

    public init(action: @escaping @Sendable () -> Void) {
        self.handler = action
    }

    public func callAsFunction() {
        handler?()
    }
}

/// An action that opens an existing document (`SwiftUI.OpenDocumentAction`).
public struct OpenDocumentAction: Sendable {
    private let handler: (@Sendable (URL) -> Void)?

    public init() {
        self.handler = nil
    }

    public init(action: @escaping @Sendable (URL) -> Void) {
        self.handler = action
    }

    public func callAsFunction(at url: URL) {
        handler?(url)
    }
}

/// A button that creates a new document (`SwiftUI.NewDocumentButton`).
public struct NewDocumentButton: View {
    public let title: Text

    public init(_ titleKey: LocalizedStringKey) {
        self.title = Text(titleKey)
    }

    public init<S: StringProtocol>(_ title: S) {
        self.title = Text(title)
    }

    public var body: AnyView {
        AnyView(
            Button(action: {}) {
                title
            }
        )
    }
}

// MARK: - DocumentGroup Scene

/// A scene that presents a document-based application interface (`SwiftUI.DocumentGroup`).
public struct DocumentGroup<Content: View>: Scene {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some Scene {
        self
    }
}

// MARK: - _FocusableModifier

/// Internal modifier that applies focusability to a view (`SwiftUI._FocusableModifier`).
public struct _FocusableModifier: ViewModifier {
    public let isFocusable: Bool

    public init(isFocusable: Bool = true) {
        self.isFocusable = isFocusable
    }

    public func body(content: Content) -> some View {
        content
    }
}
