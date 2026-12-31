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

/// Puts together up to ten ticks, as Apple's (`SwiftUI.SliderTickBuilder`).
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

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, C3>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, c3)))
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent, C4: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, TupleSliderTickContent<C3, C4>>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, TupleSliderTickContent(c3, c4))))
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent, C4: SliderTickContent, C5: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, TupleSliderTickContent<C3, TupleSliderTickContent<C4, C5>>>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, TupleSliderTickContent(c3, TupleSliderTickContent(c4, c5)))))
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent, C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, TupleSliderTickContent<C3, TupleSliderTickContent<C4, TupleSliderTickContent<C5, C6>>>>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, TupleSliderTickContent(c3, TupleSliderTickContent(c4, TupleSliderTickContent(c5, c6))))))
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent, C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent, C7: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, TupleSliderTickContent<C3, TupleSliderTickContent<C4, TupleSliderTickContent<C5, TupleSliderTickContent<C6, C7>>>>>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, TupleSliderTickContent(c3, TupleSliderTickContent(c4, TupleSliderTickContent(c5, TupleSliderTickContent(c6, c7)))))))
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent, C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent, C7: SliderTickContent, C8: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, TupleSliderTickContent<C3, TupleSliderTickContent<C4, TupleSliderTickContent<C5, TupleSliderTickContent<C6, TupleSliderTickContent<C7, C8>>>>>>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, TupleSliderTickContent(c3, TupleSliderTickContent(c4, TupleSliderTickContent(c5, TupleSliderTickContent(c6, TupleSliderTickContent(c7, c8))))))))
    }

    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent, C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent, C7: SliderTickContent, C8: SliderTickContent, C9: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9
    ) -> TupleSliderTickContent<C0, TupleSliderTickContent<C1, TupleSliderTickContent<C2, TupleSliderTickContent<C3, TupleSliderTickContent<C4, TupleSliderTickContent<C5, TupleSliderTickContent<C6, TupleSliderTickContent<C7, TupleSliderTickContent<C8, C9>>>>>>>>> {
        TupleSliderTickContent(c0, TupleSliderTickContent(c1, TupleSliderTickContent(c2, TupleSliderTickContent(c3, TupleSliderTickContent(c4, TupleSliderTickContent(c5, TupleSliderTickContent(c6, TupleSliderTickContent(c7, TupleSliderTickContent(c8, c9)))))))))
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
