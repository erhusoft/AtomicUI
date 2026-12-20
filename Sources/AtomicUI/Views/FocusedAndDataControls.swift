import Foundation
import AtomicCore

// MARK: - Gauge
/// A view that shows a value within a range (`SwiftUI.Gauge`).
public struct Gauge<Label: View, CurrentValueLabel: View, MinimumValueLabel: View, MaximumValueLabel: View>: View {
    @Environment(\.gaugeStyle) private var gaugeStyle: any GaugeStyle
    public var value: Double
    public var bounds: ClosedRange<Double>
    public var label: Label
    public var currentValueLabel: CurrentValueLabel
    public var minimumValueLabel: MinimumValueLabel
    public var maximumValueLabel: MaximumValueLabel

    public init(
        value: Double,
        in bounds: ClosedRange<Double> = 0.0...1.0,
        @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel,
        @ViewBuilder minimumValueLabel: () -> MinimumValueLabel,
        @ViewBuilder maximumValueLabel: () -> MaximumValueLabel
    ) {
        self.value = value
        self.bounds = bounds
        self.label = label()
        self.currentValueLabel = currentValueLabel()
        self.minimumValueLabel = minimumValueLabel()
        self.maximumValueLabel = maximumValueLabel()
    }

    public var body: some View {
        let span = bounds.upperBound - bounds.lowerBound
        let normalized = span > 0 ? min(max((value - bounds.lowerBound) / span, 0), 1) : 0
        let configuration = GaugeStyleConfiguration(
            value: normalized,
            currentValueLabel: CurrentValueLabel.self == EmptyView.self ? nil : AnyView(currentValueLabel),
            minimumValueLabel: MinimumValueLabel.self == EmptyView.self ? nil : AnyView(minimumValueLabel),
            maximumValueLabel: MaximumValueLabel.self == EmptyView.self ? nil : AnyView(maximumValueLabel),
            label: Label.self == EmptyView.self ? nil : AnyView(label)
        )
        return AnyView(gaugeStyle.makeBody(configuration: configuration))
    }
}

private extension GaugeStyle {
    func makeBody(configuration: GaugeStyleConfiguration) -> AnyView {
        let erased = (self as any GaugeStyle)
        func open<S: GaugeStyle>(_ style: S) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
        return _openExistential(erased, do: open)
    }
}

public extension Gauge where CurrentValueLabel == EmptyView, MinimumValueLabel == EmptyView, MaximumValueLabel == EmptyView {
    init(
        value: Double,
        in bounds: ClosedRange<Double> = 0.0...1.0,
        @ViewBuilder label: () -> Label
    ) {
        self.value = value
        self.bounds = bounds
        self.label = label()
        self.currentValueLabel = EmptyView()
        self.minimumValueLabel = EmptyView()
        self.maximumValueLabel = EmptyView()
    }
}

// MARK: - LinearGaugeStyle
/// A gauge style that displays a gauge as a linear bar (`SwiftUI.LinearGaugeStyle`).
public struct LinearGaugeStyle: GaugeStyle {
    public var tint: Color

    public init(tint: Color = .blue) {
        self.tint = tint
    }

    public func makeBody(configuration: GaugeStyleConfiguration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: tint)
    }
}

public extension GaugeStyleConfiguration {
    static var linear: LinearGaugeStyle {
        LinearGaugeStyle()
    }
}

// MARK: - DisclosureTableRow
/// A table row that can be expanded to show child rows (`SwiftUI.DisclosureTableRow`).
public struct DisclosureTableRow<Value: Identifiable, Content: TableRowContent<Value>>: TableRowContent {
    public typealias TableRowValue = Value

    public var value: Value
    public var content: Content

    public init(_ value: Value, @TableRowBuilder<Value> content: () -> Content) {
        self.value = value
        self.content = content()
    }

    public var body: some TableRowContent<Value> {
        content
    }
}

// MARK: - GestureState and GestureStateGesture
/// A property wrapper type that updates a gesture's state as the gesture changes (`SwiftUI.GestureState`).
@propertyWrapper
public struct GestureState<Value>: DynamicProperty {
    private var initialValue: Value
    private var storage: Value

    public init(initialValue: Value) {
        self.initialValue = initialValue
        self.storage = initialValue
    }

    public init(wrappedValue: Value) {
        self.initialValue = wrappedValue
        self.storage = wrappedValue
    }

    public var wrappedValue: Value {
        get { storage }
        set { storage = newValue }
    }

    public mutating func reset() {
        storage = initialValue
    }
}

public struct GestureStateGesture<G: Gesture, State>: Gesture {
    public typealias Value = G.Value

    public var gesture: G
    public var state: GestureState<State>
    public var bodyAction: (G.Value, inout State, Transaction) -> Void

    public init(gesture: G, state: GestureState<State>, bodyAction: @escaping (G.Value, inout State, Transaction) -> Void) {
        self.gesture = gesture
        self.state = state
        self.bodyAction = bodyAction
    }

    public var body: Never {
        fatalError("GestureStateGesture cannot be evaluated directly")
    }
}

public extension Gesture {
    func updating<State>(
        _ state: GestureState<State>,
        body: @escaping (Self.Value, inout State, Transaction) -> Void
    ) -> GestureStateGesture<Self, State> {
        GestureStateGesture(gesture: self, state: state, bodyAction: body)
    }
}

// MARK: - FocusedValue, FocusedBinding, FocusedObject
/// A property wrapper for reading a value from the current focus state (`SwiftUI.FocusedValue`).
@propertyWrapper
public struct FocusedValue<Value>: DynamicProperty {
    public var keyPath: KeyPath<FocusedValues, Value?>

    public init(_ keyPath: KeyPath<FocusedValues, Value?>) {
        self.keyPath = keyPath
    }

    public var wrappedValue: Value? {
        nil
    }
}

/// A property wrapper for reading and writing a binding from the current focus state (`SwiftUI.FocusedBinding`).
@propertyWrapper
public struct FocusedBinding<Value>: DynamicProperty {
    public var keyPath: KeyPath<FocusedValues, Binding<Value>?>

    public init(_ keyPath: KeyPath<FocusedValues, Binding<Value>?>) {
        self.keyPath = keyPath
    }

    public var wrappedValue: Binding<Value>? {
        nil
    }
}

/// A property wrapper for an observable object in focus (`SwiftUI.FocusedObject`).
@propertyWrapper
public struct FocusedObject<ObjectType: AnyObject>: DynamicProperty {
    public var objectType: ObjectType.Type

    public init(_ objectType: ObjectType.Type) {
        self.objectType = objectType
    }

    public var wrappedValue: ObjectType? {
        nil
    }
}

// MARK: - FocusInteractions
/// Options for configuring focus interactions (`SwiftUI.FocusInteractions`).
public struct FocusInteractions: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let activate = FocusInteractions(rawValue: 1 << 0)
    public static let edit = FocusInteractions(rawValue: 1 << 1)
}

// MARK: - FetchRequest and FetchedResults
/// A collection of results returned by a CoreData or persistence fetch request (`SwiftUI.FetchedResults`).
public struct FetchedResults<Result>: RandomAccessCollection, Sendable where Result: Sendable {
    public typealias Element = Result
    public typealias Index = Int

    public var elements: [Result]

    public init(elements: [Result] = []) {
        self.elements = elements
    }

    public var startIndex: Int { elements.startIndex }
    public var endIndex: Int { elements.endIndex }

    public subscript(position: Int) -> Result {
        elements[position]
    }
}

/// A property wrapper type that retrieves entities from a persistent store (`SwiftUI.FetchRequest`).
@propertyWrapper
public struct FetchRequest<Result>: DynamicProperty where Result: Sendable {
    public var entityName: String
    public var sortDescriptors: [String]
    public var predicateFormat: String?

    public init(entityName: String, sortDescriptors: [String] = [], predicateFormat: String? = nil) {
        self.entityName = entityName
        self.sortDescriptors = sortDescriptors
        self.predicateFormat = predicateFormat
    }

    public var wrappedValue: FetchedResults<Result> {
        FetchedResults<Result>()
    }

    /// Configuration for a fetch request (`SwiftUI.FetchRequest.Configuration`).
    public struct Configuration: Sendable {
        public var entityName: String
        public var sortDescriptors: [String]
        public var predicateFormat: String?

        public init(entityName: String, sortDescriptors: [String] = [], predicateFormat: String? = nil) {
            self.entityName = entityName
            self.sortDescriptors = sortDescriptors
            self.predicateFormat = predicateFormat
        }
    }
}

/// A property wrapper type that retrieves sectioned entities from a persistent store (`SwiftUI.SectionedFetchRequest`).
@propertyWrapper
public struct SectionedFetchRequest<SectionIdentifier: Hashable & Sendable, Result: Sendable>: DynamicProperty {
    public var sectionIdentifier: SectionIdentifier
    public var sortDescriptors: [String]
    public var predicateFormat: String?

    public init(sectionIdentifier: SectionIdentifier, sortDescriptors: [String] = [], predicateFormat: String? = nil) {
        self.sectionIdentifier = sectionIdentifier
        self.sortDescriptors = sortDescriptors
        self.predicateFormat = predicateFormat
    }

    public var wrappedValue: [FetchedResults<Result>] {
        []
    }

    /// Configuration for a sectioned fetch request (`SwiftUI.SectionedFetchRequest.Configuration`).
    public struct Configuration: Sendable {
        public var sectionIdentifier: SectionIdentifier
        public var sortDescriptors: [String]
        public var predicateFormat: String?

        public init(sectionIdentifier: SectionIdentifier, sortDescriptors: [String] = [], predicateFormat: String? = nil) {
            self.sectionIdentifier = sectionIdentifier
            self.sortDescriptors = sortDescriptors
            self.predicateFormat = predicateFormat
        }
    }
}

// MARK: - FileDialogBrowserOptions
/// Options for configuring file dialog browsers (`SwiftUI.FileDialogBrowserOptions`).
public struct FileDialogBrowserOptions: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let allowsMultipleSelection = FileDialogBrowserOptions(rawValue: 1 << 0)
    public static let showsHiddenFiles = FileDialogBrowserOptions(rawValue: 1 << 1)
}

// MARK: - FindContext
/// Context information about a find interaction in views (`SwiftUI.FindContext`).
public struct FindContext: Sendable, Hashable {
    public var isPresented: Bool
    public var searchText: String
    public var isCaseSensitive: Bool

    public init(isPresented: Bool = false, searchText: String = "", isCaseSensitive: Bool = false) {
        self.isPresented = isPresented
        self.searchText = searchText
        self.isCaseSensitive = isCaseSensitive
    }
}

// MARK: - FillShapeStyle
/// A shape style that wraps another shape style with a fill configuration (`SwiftUI.FillShapeStyle`).
public struct FillShapeStyle<S: ShapeStyle>: ShapeStyle, Sendable where S: Sendable {
    public var style: S
    public var fillStyle: FillStyle

    public init(style: S, fillStyle: FillStyle = FillStyle()) {
        self.style = style
        self.fillStyle = fillStyle
    }
}
