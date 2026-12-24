import Foundation
import struct AtomicGraphics.CGRect
import struct AtomicGraphics.CGPoint
import struct AtomicGraphics.CGSize
@_spi(Host) import AtomicCore

/// A role that describes the purpose and appearance of a button.
public struct ButtonRole: Equatable, Sendable {
    private enum RoleKind: Equatable, Sendable {
        case destructive
        case cancel
    }

    private let kind: RoleKind

    private init(kind: RoleKind) {
        self.kind = kind
    }

    /// A button role indicating a destructive action.
    public static let destructive: ButtonRole = ButtonRole(kind: .destructive)

    /// A button role indicating a cancellation action.
    public static let cancel: ButtonRole = ButtonRole(kind: .cancel)

    public static func == (a: ButtonRole, b: ButtonRole) -> Bool {
        a.kind == b.kind
    }
}

/// The border shape applied to buttons within a view hierarchy.
public struct ButtonBorderShape: Equatable, Sendable {
    private enum ShapeKind: Equatable, Sendable {
        case automatic
        case capsule
        case roundedRectangle(Double?)
        case circle
    }

    private let kind: ShapeKind

    private init(kind: ShapeKind) {
        self.kind = kind
    }

    /// An automatic border shape determined by the platform and context.
    public static let automatic: ButtonBorderShape = ButtonBorderShape(kind: .automatic)

    /// A capsule border shape.
    public static let capsule: ButtonBorderShape = ButtonBorderShape(kind: .capsule)

    /// A standard rounded rectangle border shape.
    public static let roundedRectangle: ButtonBorderShape = ButtonBorderShape(kind: .roundedRectangle(nil))

    /// A rounded rectangle border shape with an explicit corner radius.
    public static func roundedRectangle(radius: CGFloat) -> ButtonBorderShape {
        ButtonBorderShape(kind: .roundedRectangle(Double(radius)))
    }

    /// A circular border shape.
    public static let circle: ButtonBorderShape = ButtonBorderShape(kind: .circle)

    public static func == (a: ButtonBorderShape, b: ButtonBorderShape) -> Bool {
        a.kind == b.kind
    }
}

/// What `buttonBorderShape(_:)` says where a shape is drawn. A border shape draws the one of its surroundings, whatever
/// its own is, as in SwiftUI on the Mac.
enum _ButtonBorder {
    @TaskLocal static var current: (shape: ButtonBorderShape, size: ControlSize) = (.automatic, .regular)
}

extension ButtonBorderShape: InsettableShape {
    public func path(in rect: LayoutRect) -> Path {
        let (shape, size) = _ButtonBorder.current
        switch shape.kind {
        case .automatic, .roundedRectangle(.none):
            // Small and very large ones are round at the sides.
            guard size == .regular || size == .large else { return Capsule().path(in: rect) }
            return RoundedRectangle(cornerRadius: (min(rect.width, rect.height) * 0.18).rounded()).path(in: rect)
        case .roundedRectangle(.some(let radius)): return RoundedRectangle(cornerRadius: radius).path(in: rect)
        case .capsule: return Capsule().path(in: rect)
        case .circle: return Circle().path(in: rect)
        }
    }

    public func inset(by amount: CGFloat) -> some InsettableShape { AtomicCore.InsetShape(shape: self, amount: amount) }

    public typealias AnimatableData = EmptyAnimatableData
}

extension Shape where Self == ButtonBorderShape {
    /// A button border shape for clipping or styling.
    public static var buttonBorder: ButtonBorderShape {
        ButtonBorderShape.automatic
    }
}

private struct ButtonBorderShapeKey: EnvironmentKey {
    static let defaultValue: ButtonBorderShape = .automatic
}

extension EnvironmentValues {
    public var _buttonBorderShape: ButtonBorderShape {
        get { self[ButtonBorderShapeKey.self] }
        set { self[ButtonBorderShapeKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the border shape for buttons within this view.
    public func buttonBorderShape(_ shape: ButtonBorderShape) -> some View {
        modifier(_ButtonBorderModifier(shape: shape)).environment(\._buttonBorderShape, shape)
    }
}

/// Lets the shapes inside draw the border of the buttons.
private struct _ButtonBorderModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let shape: ButtonBorderShape
    @Environment(\.controlSize) private var size

    func body(content: Content) -> some View {
        content._drawing { [shape, size] draw in _ButtonBorder.$current.withValue((shape, size), operation: draw) }
    }
}

/// The repeat behavior for button presses.
public struct ButtonRepeatBehavior: Hashable, Sendable {
    private enum BehaviorKind: Hashable, Sendable {
        case automatic
        case enabled
        case disabled
    }

    private let kind: BehaviorKind

    private init(kind: BehaviorKind) {
        self.kind = kind
    }

    /// The default platform behavior for repeat presses.
    public static let automatic: ButtonRepeatBehavior = ButtonRepeatBehavior(kind: .automatic)

    /// Repeat press behavior is enabled.
    public static let enabled: ButtonRepeatBehavior = ButtonRepeatBehavior(kind: .enabled)

    /// Repeat press behavior is disabled.
    public static let disabled: ButtonRepeatBehavior = ButtonRepeatBehavior(kind: .disabled)

    public static func == (a: ButtonRepeatBehavior, b: ButtonRepeatBehavior) -> Bool {
        a.kind == b.kind
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
    }
}

private struct ButtonRepeatBehaviorKey: EnvironmentKey {
    static let defaultValue: ButtonRepeatBehavior = .automatic
}

extension EnvironmentValues {
    /// The button repeat behavior in the environment.
    public var buttonRepeatBehavior: ButtonRepeatBehavior {
        get { self[ButtonRepeatBehaviorKey.self] }
        set { self[ButtonRepeatBehaviorKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Configures the repeat behavior of buttons inside this view.
    public func buttonRepeatBehavior(_ behavior: ButtonRepeatBehavior) -> some View {
        environment(\.buttonRepeatBehavior, behavior)
    }
}

/// The visual prominence of badges in the view hierarchy.
public struct BadgeProminence: Hashable, Sendable {
    private enum ProminenceKind: Hashable, Sendable {
        case decreased
        case standard
        case increased
    }

    private let kind: ProminenceKind

    private init(kind: ProminenceKind) {
        self.kind = kind
    }

    /// Decreased badge prominence.
    public static let decreased: BadgeProminence = BadgeProminence(kind: .decreased)

    /// Standard badge prominence.
    public static let standard: BadgeProminence = BadgeProminence(kind: .standard)

    /// Increased badge prominence.
    public static let increased: BadgeProminence = BadgeProminence(kind: .increased)

    public static func == (a: BadgeProminence, b: BadgeProminence) -> Bool {
        a.kind == b.kind
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
    }
}

private struct BadgeProminenceKey: EnvironmentKey {
    static let defaultValue: BadgeProminence = .standard
}

extension EnvironmentValues {
    /// The badge prominence in the environment.
    public var badgeProminence: BadgeProminence {
        get { self[BadgeProminenceKey.self] }
        set { self[BadgeProminenceKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the prominence of badges in this view hierarchy.
    @inlinable
    public func badgeProminence(_ prominence: BadgeProminence) -> some View {
        environment(\.badgeProminence, prominence)
    }
}

/// A gesture recognizing button interactions including press and release phases.
public struct _ButtonGesture: _RemoveGlobalActorIsolation, Gesture {
    public typealias Body = Never
    public typealias Value = Void

    public var action: @MainActor () -> Void
    public var pressingAction: (@MainActor (Bool) -> Void)?

    public init(action: @escaping @MainActor () -> Void, pressing: (@MainActor (Bool) -> Void)? = nil) {
        self.action = action
        self.pressingAction = pressing
    }
}

nonisolated extension View {
    /// Adds a button gesture recognizing pressing state changes and activation.
    @MainActor @preconcurrency
    public func _onButtonGesture(pressing: (@MainActor (Bool) -> Void)? = nil, perform action: @escaping @MainActor () -> Void) -> some View {
        gesture(_ButtonGesture(action: action, pressing: pressing))
    }
}
