import Foundation
import struct AtomicGraphics.CGRect
import struct AtomicGraphics.CGPoint
import class AtomicKit.NSWindow
@_spi(Host) import AtomicCore

// MARK: - SelectionShapeStyle
/// A shape style representing the selection appearance (`SwiftUI.SelectionShapeStyle`).
public struct SelectionShapeStyle: ShapeStyle, Sendable {
    public init() {}
}

// MARK: - SensoryFeedback
/// A type that represents haptic or sensory feedback patterns (`SwiftUI.SensoryFeedback`).
public struct SensoryFeedback: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let success = SensoryFeedback(rawValue: 0)
    public static let warning = SensoryFeedback(rawValue: 1)
    public static let error = SensoryFeedback(rawValue: 2)
    public static let selection = SensoryFeedback(rawValue: 3)
    public static let impact = SensoryFeedback(rawValue: 4)
}

// MARK: - SequenceGesture
/// A gesture that is a sequence of two gestures (`SwiftUI.SequenceGesture`).
public struct SequenceGesture<First: Gesture, Second: Gesture>: Gesture {
    public enum Value {
        case first(First.Value)
        case second(First.Value, Second.Value?)
    }

    public var first: First
    public var second: Second

    public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }

    public var body: Never {
        fatalError("SequenceGesture cannot evaluate body directly")
    }
}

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

/// A gesture that recognizes spatial taps (`SwiftUI.SpatialTapGesture`).
public struct SpatialTapGesture: _GestureRecognitionProviding {
    public typealias Value = AtomicGraphics.CGPoint.PlatformValue

    public var count: Int
    public var coordinateSpace: CoordinateSpace

    public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) {
        self.count = count
        self.coordinateSpace = coordinateSpace
    }

    public init(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol) {
        self.init(count: count, coordinateSpace: coordinateSpace.coordinateSpace)
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .spatialTap(count: count, coordinateSpace: coordinateSpace) { sample in
            sample.location.graphicsPoint.platformValue
        }
    }

    public var body: Never {
        fatalError("SpatialTapGesture cannot evaluate body directly")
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
    @MainActor public func makeSettingsWindow() -> NSWindow {
        let hostingView = NSHostingView(rootView: content)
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
    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let copy = self
        _SettingsWindowManager.shared.register { copy.makeSettingsWindow() }
        return []
    }
    #endif
}

/// A control that opens the app settings window (`SwiftUI.SettingsLink`).
public struct SettingsLink<Label: View>: View {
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

// MARK: - ShareLink and SharePreview
/// A representation of item preview data used in share links (`SwiftUI.SharePreview`).
public struct SharePreview<PreviewImage: View, PreviewIcon: View>: @unchecked Sendable {
    public var title: String
    public var image: PreviewImage
    public var icon: PreviewIcon

    public init(_ titleKey: String, image: PreviewImage, icon: PreviewIcon) {
        self.title = titleKey
        self.image = image
        self.icon = icon
    }
}

public extension SharePreview where PreviewIcon == EmptyView {
    init(_ titleKey: String, image: PreviewImage) {
        self.title = titleKey
        self.image = image
        self.icon = EmptyView()
    }
}

public extension SharePreview where PreviewImage == EmptyView, PreviewIcon == EmptyView {
    init(_ titleKey: String) {
        self.title = titleKey
        self.image = EmptyView()
        self.icon = EmptyView()
    }
}

/// A control that presents a share interface for sharing data (`SwiftUI.ShareLink`).
public struct ShareLink<Data: Sendable, Label: View, PreviewImage: View, PreviewIcon: View>: View {
    public var item: Data
    public var preview: SharePreview<PreviewImage, PreviewIcon>?
    public var label: Label

    public init(
        item: Data,
        preview: SharePreview<PreviewImage, PreviewIcon>,
        @ViewBuilder label: () -> Label
    ) {
        self.item = item
        self.preview = preview
        self.label = label()
    }

    public var body: some View {
        Button(action: {}) {
            label
        }
    }
}

public extension ShareLink where Label == DefaultShareLinkLabel, PreviewImage == EmptyView, PreviewIcon == EmptyView {
    init(item: Data) {
        self.item = item
        self.preview = nil
        self.label = DefaultShareLinkLabel()
    }

    init(_ titleKey: String, item: Data) {
        self.item = item
        self.preview = nil
        self.label = DefaultShareLinkLabel()
    }
}

public extension ShareLink where Label == DefaultShareLinkLabel {
    init(item: Data, preview: SharePreview<PreviewImage, PreviewIcon>) {
        self.item = item
        self.preview = preview
        self.label = DefaultShareLinkLabel()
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
}

/// Triggers that cause a submission event (`SwiftUI.SubmitTriggers`).
public struct SubmitTriggers: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let text = SubmitTriggers(rawValue: 1 << 0)
}

// MARK: - SubscriptionView, SurroundingsEffect, SymbolEffectTransition
/// A view that observes and subscribes to asynchronous publishers or sequences (`SwiftUI.SubscriptionView`).
public struct SubscriptionView<Content: View>: View {
    public var content: Content

    public init(content: Content) {
        self.content = content
    }

    public var body: some View {
        content
    }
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
public struct SymbolEffectTransition: Sendable, Hashable {
    public init() {}
}

// MARK: - TabContentBuilder, TabCustomizationBehavior, TabViewCustomization
/// A result builder for constructing tab contents (`SwiftUI.TabContentBuilder`).
public struct TupleTabContent<T0: TabContent, T1: TabContent>: TabContent {
    public var t0: T0
    public var t1: T1

    public init(_ t0: T0, _ t1: T1) {
        self.t0 = t0
        self.t1 = t1
    }
}

public struct TabContentBuilder {
    public static func buildBlock<T: TabContent>(_ tab: T) -> T {
        tab
    }

    public static func buildBlock<T0: TabContent, T1: TabContent>(_ t0: T0, _ t1: T1) -> TupleTabContent<T0, T1> {
        TupleTabContent(t0, t1)
    }
}

/// The customization behavior of tabs (`SwiftUI.TabCustomizationBehavior`).
public struct TabCustomizationBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = TabCustomizationBehavior(rawValue: 0)
    public static let disabled = TabCustomizationBehavior(rawValue: 1)
}

/// Customization state for an individual tab (`SwiftUI.TabViewCustomization.TabCustomization`).
public struct TabCustomization: Sendable, Hashable {
    public var isHidden: Bool

    public init(isHidden: Bool = false) {
        self.isHidden = isHidden
    }
}

/// An object representing tab view customization state (`SwiftUI.TabViewCustomization`).
public struct TabViewCustomization: Sendable, Hashable {
    private var sections: [String: SectionCustomization] = [:]
    private var tabs: [String: TabCustomization] = [:]

    public init() {}

    /// Customization options for tab view sections (`SwiftUI.TabViewCustomization.SectionCustomization`).
    public struct SectionCustomization: Sendable, Hashable {
        public var isHidden: Bool

        public init(isHidden: Bool = false) {
            self.isHidden = isHidden
        }
    }

    public subscript(section id: String) -> SectionCustomization {
        get { sections[id] ?? SectionCustomization() }
        set { sections[id] = newValue }
    }

    public subscript(tab id: String) -> TabCustomization {
        get { tabs[id] ?? TabCustomization() }
        set { tabs[id] = newValue }
    }

    public mutating func resetVisibility() {
        sections.removeAll()
        tabs.removeAll()
    }
}

// MARK: - TableColumnCustomization, TableColumnCustomizationBehavior, TableColumnForEach
/// Customization state of a table column (`SwiftUI.TableColumnCustomization`).
public struct TableColumnCustomization: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = TableColumnCustomization(rawValue: 0)
    public static let disabled = TableColumnCustomization(rawValue: 1)
}

/// Customization behavior of a table column (`SwiftUI.TableColumnCustomizationBehavior`).
public struct TableColumnCustomizationBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = TableColumnCustomizationBehavior(rawValue: 0)
    public static let disabled = TableColumnCustomizationBehavior(rawValue: 1)
}

/// A structure that computes columns on demand from an underlying collection of data (`SwiftUI.TableColumnForEach`).
public struct TableColumnForEach<Data: RandomAccessCollection, Content: TableColumnContent<Data.Element>>: TableColumnContent {
    public typealias RowValue = Data.Element

    public var data: Data
    public var content: (Data.Element) -> Content

    public init(_ data: Data, @TableColumnBuilder<Data.Element> content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }
}
