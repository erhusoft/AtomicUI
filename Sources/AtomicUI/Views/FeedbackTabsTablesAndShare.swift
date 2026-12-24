#if canImport(Symbols)
import Symbols
#endif
import Combine
import Foundation
import struct AtomicGraphics.CGRect
import struct AtomicGraphics.CGPoint
import class AtomicKit.NSWindow
@_spi(Host) import AtomicCore

// MARK: - Spatial Gestures and Events
/// A collection of spatial input events (`SwiftUI.SpatialEventCollection`).
public struct SpatialEventCollection: RandomAccessCollection, Equatable, Sendable {
    public struct Event: Sendable, Hashable {
        public struct ID: Sendable, Hashable {
            public var value: UUID
            public init(value: UUID = UUID()) {
                self.value = value
            }
        }

        public enum Kind: Sendable, Hashable {
            case touch
            case pointer
            case indirect
        }

        public struct InputDevicePose: Sendable, Hashable {
            private var graphicsPosition: AtomicGraphics.CGPoint

            public var position: AtomicGraphics.CGPoint.PlatformValue {
                get { graphicsPosition.platformValue }
                set { graphicsPosition = .init(platformValue: newValue) }
            }

            public init(position: AtomicGraphics.CGPoint.PlatformValue = .zero) {
                self.init(graphicsPosition: .init(platformValue: position))
            }

            init(graphicsPosition: AtomicGraphics.CGPoint) {
                self.graphicsPosition = graphicsPosition
            }
        }

        public var id: ID
        public var kind: Kind
        public var phase: Phase
        private var graphicsLocation: AtomicGraphics.CGPoint
        public var location: AtomicGraphics.CGPoint.PlatformValue {
            get { graphicsLocation.platformValue }
            set { graphicsLocation = .init(platformValue: newValue) }
        }
        public var devicePose: InputDevicePose

        public init(id: ID = ID(), kind: Kind = .touch, location: AtomicGraphics.CGPoint.PlatformValue = .zero,
                    devicePose: InputDevicePose = InputDevicePose(), phase: Phase = .active) {
            self.init(id: id, kind: kind, graphicsLocation: .init(platformValue: location),
                      devicePose: devicePose, phase: phase)
        }

        init(id: ID, kind: Kind, graphicsLocation: AtomicGraphics.CGPoint, devicePose: InputDevicePose, phase: Phase) {
            self.id = id
            self.kind = kind
            self.phase = phase
            self.graphicsLocation = graphicsLocation
            self.devicePose = devicePose
        }
    }

    public typealias Element = Event
    public typealias Index = Int

    public var events: [Event]

    public init(events: [Event] = []) {
        self.events = events
    }

    public var startIndex: Int { events.startIndex }
    public var endIndex: Int { events.endIndex }

    public subscript(position: Int) -> Event {
        events[position]
    }
}

/// A gesture that recognizes spatial input events (`SwiftUI.SpatialEventGesture`).
public struct SpatialEventGesture: _GestureRecognitionProviding {
    public typealias Value = SpatialEventCollection
    public var coordinateSpace: CoordinateSpace

    public init(coordinateSpace: CoordinateSpace = .local) {
        self.coordinateSpace = coordinateSpace
    }

    public init(coordinateSpace: some CoordinateSpaceProtocol) {
        self.init(coordinateSpace: coordinateSpace.coordinateSpace)
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .spatialEvents(in: coordinateSpace) { sample in
            let location = sample.location.graphicsPoint
            let phase: Value.Event.Phase = switch sample.phase {
            case .began: .began
            case .changed: .active
            case .ended: .ended
            case .cancelled: .cancelled
            }
            return Value(events: [.init(id: .init(value: sample.id), kind: .pointer,
                                        graphicsLocation: location, devicePose: .init(graphicsPosition: location), phase: phase)])
        }
    }

    public var body: Never {
        fatalError("SpatialEventGesture cannot evaluate body directly")
    }
}

// MARK: - Settings and SettingsLink
#if os(macOS) || os(Windows)
/// Manages the single reusable Settings window registered by a `Settings` scene and opened by `SettingsLink`.
@MainActor final class _SettingsWindowManager {
    static let shared = _SettingsWindowManager()
    private var builder: (() -> NSWindow)?
    private(set) var window: NSWindow?

    func register(_ makeWindow: @escaping () -> NSWindow) {
        builder = makeWindow
        window = nil
    }

    @discardableResult
    func open() -> NSWindow? {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            return existing
        }
        guard let makeWindow = builder else { return nil }
        let created = makeWindow()
        window = created
        created.makeKeyAndOrderFront(nil)
        return created
    }

    func reset() {
        window?.close()
        window = nil
        builder = nil
    }
}
#endif

/// A scene that presents an app settings interface (`SwiftUI.Settings`).
public struct Settings<Content: View>: Scene, _SceneInternal {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some Scene {
        WindowGroup(Text("Settings")) {
            content
        }
    }

    #if os(macOS) || os(Windows)
    @MainActor @preconcurrency public func makeSettingsWindow() -> NSWindow {
        let hostingView = NSHostingView(inScene: content)
        let contentRect = AtomicGraphics.CGRect(x: 200, y: 200, width: 520, height: 360)
        let window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        hostingView.frame = AtomicGraphics.CGRect(origin: .zero, size: contentRect.size).platformValue
        window.setNativeContentView(hostingView)
        return window
    }

    /// Registers the settings scene without opening its window on launch (matching macOS behavior).
    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let copy = self
        _SettingsWindowManager.shared.register { copy.makeSettingsWindow() }
        return []
    }
    #endif
}

/// A control that opens the app settings window (`SwiftUI.SettingsLink`).
public struct SettingsLink<Label: View>: _RemoveGlobalActorIsolation, View {
    public var label: Label

    public init(@ViewBuilder label: () -> Label) {
        self.label = label()
    }

    public var body: some View {
        Button(action: {
            #if os(macOS) || os(Windows)
            MainActor.assumeIsolated {
                _ = _SettingsWindowManager.shared.open()
            }
            #endif
        }) {
            label
        }
    }
}

public extension SettingsLink where Label == DefaultSettingsLinkLabel {
    init() {
        self.label = DefaultSettingsLinkLabel()
    }
}

// MARK: - SnapshotData and SnapshotResponse
/// Snapshot rendering data (`SwiftUI.SnapshotData`).
public struct SnapshotData: Sendable, Hashable {
    public init() {}
}

/// Response returned from a snapshot rendering request (`SwiftUI.SnapshotResponse`).
public struct SnapshotResponse: Sendable, Hashable {
    public var isSuccess: Bool

    public init(isSuccess: Bool = true) {
        self.isSuccess = isSuccess
    }
}

// MARK: - SpacerSizing, SpringLoadingBehavior, SubmitLabel, SubmitTriggers
/// Sizing behavior for spacers (`SwiftUI.SpacerSizing`).
public struct SpacerSizing: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let flexible = SpacerSizing(rawValue: 0)
    public static let fixed = SpacerSizing(rawValue: 1)
}

/// Behavior of views responding to spring-loaded dragging interactions (`SwiftUI.SpringLoadingBehavior`).
public struct SpringLoadingBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = SpringLoadingBehavior(rawValue: 0)
    public static let disabled = SpringLoadingBehavior(rawValue: 1)
    public static let enabled = SpringLoadingBehavior(rawValue: 2)
}

/// Labels associated with keyboard submit actions (`SwiftUI.SubmitLabel`).
public struct SubmitLabel: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let `return` = SubmitLabel(rawValue: 0)
    public static let done = SubmitLabel(rawValue: 1)
    public static let go = SubmitLabel(rawValue: 2)
    public static let search = SubmitLabel(rawValue: 3)
    public static let send = SubmitLabel(rawValue: 4)
    public static let next = SubmitLabel(rawValue: 5)
    public static let `continue` = SubmitLabel(rawValue: 6)
    public static let join = SubmitLabel(rawValue: 7)
    public static let route = SubmitLabel(rawValue: 8)
}

/// Triggers that cause a submission event (`SwiftUI.SubmitTriggers`).
public struct SubmitTriggers: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let text = SubmitTriggers(rawValue: 1 << 0)
    public static let search = SubmitTriggers(rawValue: 1 << 1)
}

// MARK: - SubscriptionView, SurroundingsEffect, SymbolEffectTransition
/// A view that runs an action with each value of a publisher while it is shown (`SwiftUI.SubscriptionView`).
public struct SubscriptionView<PublisherType: Publisher, Content: View>: _RemoveGlobalActorIsolation, View where PublisherType.Failure == Never {
    public var content: Content
    public var publisher: PublisherType
    public var action: (PublisherType.Output) -> Void

    public init(content: Content, publisher: PublisherType, action: @escaping (PublisherType.Output) -> Void) {
        self.content = content
        self.publisher = publisher
        self.action = action
    }

    public var body: some View { content.onReceive(publisher, perform: action) }
}

/// An effect adjusting the surrounding environment or passthrough (`SwiftUI.SurroundingsEffect`).
public struct SurroundingsEffect: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let systemDefault = SurroundingsEffect(rawValue: 0)
    public static let dimmed = SurroundingsEffect(rawValue: 1)
}

/// A transition associated with symbol effects (`SwiftUI.SymbolEffectTransition`).
public struct SymbolEffectTransition: Sendable {
    let speed: Double

    public init() { speed = 1 }

    #if canImport(Symbols)
    public init<T: TransitionSymbolEffect & SymbolEffect>(effect: T, options: SymbolEffectOptions) {
        speed = SymbolEffectSettings(options).speed
    }
    #endif
}

extension SymbolEffectTransition: Transition {
    /// The view fades and grows into place, as a symbol that appears.
    public func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .scaleEffect(phase.isIdentity ? 1 : 0.5)
            .transaction { if speed != 1 { $0.animation = $0.animation?.speed(speed) } }
    }
}

nonisolated extension Transition where Self == SymbolEffectTransition {
    /// Has the symbols appear and disappear with the effect of the system (`SwiftUI.Transition.symbolEffect`).
    public static var symbolEffect: SymbolEffectTransition { SymbolEffectTransition() }

    #if canImport(Symbols)
    /// Has the symbols appear and disappear with `effect` (`SwiftUI.Transition.symbolEffect(_:options:)`).
    public static func symbolEffect<T: TransitionSymbolEffect & SymbolEffect>(
        _ effect: T, options: SymbolEffectOptions = .default
    ) -> SymbolEffectTransition {
        SymbolEffectTransition(effect: effect, options: options)
    }
    #endif
}

