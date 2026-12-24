import AtomicCore

// MARK: - PrimitiveButtonStyle & Configuration

/// The properties of a primitive button instance being styled (`SwiftUI.PrimitiveButtonStyleConfiguration`).
public struct PrimitiveButtonStyleConfiguration: @unchecked Sendable {
    /// A type-erased part of the control.
    public typealias Label = AnyView
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    public let label: AnyView
    /// The role of the button, such as `.destructive`.
    public let role: ButtonRole?
    private let action: () -> Void

    public init(label: AnyView, role: ButtonRole? = nil, trigger: @escaping () -> Void) {
        self.label = label
        self.role = role
        self.action = trigger
    }

    /// Runs the button's action. The style decides when: a primitive style handles the interaction itself.
    public func trigger() {
        action()
    }
}

/// A type that applies custom interaction behavior and visual styling to all buttons within a view hierarchy (`SwiftUI.PrimitiveButtonStyle`).
@MainActor @preconcurrency public protocol PrimitiveButtonStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = PrimitiveButtonStyleConfiguration

    @ViewBuilder func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> Self.Body
}

struct PrimitiveButtonStyleKey: EnvironmentKey {
    static let defaultValue: (any PrimitiveButtonStyle)? = nil
}

extension EnvironmentValues {
    public var primitiveButtonStyle: (any PrimitiveButtonStyle)? {
        get { self[PrimitiveButtonStyleKey.self] }
        set { self[PrimitiveButtonStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets a style that draws the buttons within this view and decides when their actions run. It takes the place of
    /// any style set further out, and a style set further in takes its place.
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View {
        transformEnvironment(\.self) { environment in
            // The styles of the system leave to the button when it answers.
            if let system = style as? any _SystemButtonStyle {
                environment.buttonStyle = system._asButtonStyle
                environment.primitiveButtonStyle = nil
            } else {
                environment.primitiveButtonStyle = style
            }
        }
    }
}

// MARK: - SliderTicks System

/// A specification for ticks displayed on a slider (`SwiftUI.SliderTickContent`).
public protocol SliderTickContent {
    associatedtype Body: SliderTickContent

    @SliderTickBuilder var body: Self.Body { get }
}

public struct _EmptySliderTickContent: SliderTickContent {
    public init() {}
    public var body: _EmptySliderTickContent { self }
}

/// A tick mark positioned along a slider's track (`SwiftUI.SliderTick`).
public struct SliderTick: SliderTickContent, Sendable, Equatable {
    public let value: Double

    public init(at value: Double) {
        self.value = value
    }

    public var body: _EmptySliderTickContent {
        _EmptySliderTickContent()
    }
}

public struct TupleSliderTickContent<C0: SliderTickContent, C1: SliderTickContent>: SliderTickContent {
    public let c0: C0
    public let c1: C1

    public init(_ c0: C0, _ c1: C1) {
        self.c0 = c0
        self.c1 = c1
    }

    public var body: _EmptySliderTickContent {
        _EmptySliderTickContent()
    }
}

@resultBuilder
public struct SliderTickBuilder {
    public static func buildBlock() -> _EmptySliderTickContent {
        _EmptySliderTickContent()
    }

    public static func buildBlock<C: SliderTickContent>(_ content: C) -> C {
        content
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent>(_ c0: C0, _ c1: C1) -> TupleSliderTickContent<C0, C1> {
        TupleSliderTickContent(c0, c1)
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent>(_ c0: C0, _ c1: C1, _ c2: C2) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, C2>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, c2))
    }
}

public struct SliderTickContentForEach<Data: RandomAccessCollection, Content: SliderTickContent>: SliderTickContent {
    public let data: Data
    public let content: (Data.Element) -> Content

    public init(_ data: Data, @SliderTickBuilder content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }

    public var body: _EmptySliderTickContent {
        _EmptySliderTickContent()
    }
}

// MARK: - PreviewProvider Protocol

/// A type that produces view previews in Xcode (`SwiftUI.PreviewProvider`).
@MainActor @preconcurrency public protocol PreviewProvider {
    associatedtype Previews: View

    @ViewBuilder static var previews: Self.Previews { get }
}

@MainActor @preconcurrency public protocol _PreviewProvider: PreviewProvider {}

public protocol _PreviewProviderLocator {}
