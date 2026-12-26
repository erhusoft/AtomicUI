import Foundation
#if os(macOS)
import AppKit
#endif
@_spi(Host) import AtomicCore

/// Layout options for platform view representables.
public struct _PlatformViewRepresentableLayoutOptions: OptionSet, Sendable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let allowAppKitClipping = _PlatformViewRepresentableLayoutOptions(rawValue: 1 << 0)
    public static let allowsHitTesting = _PlatformViewRepresentableLayoutOptions(rawValue: 1 << 1)
    public static let isOpaque = _PlatformViewRepresentableLayoutOptions(rawValue: 1 << 2)
}

#if os(macOS)
/// Without an animation what is changed is changed when this returns, and so is it told [O: small program].
@MainActor private func _animate(with transaction: Transaction, changes: () -> Void, completion: (() -> Void)?) {
    guard transaction.animation != nil, !transaction.disablesAnimations else {
        changes()
        completion?()
        return
    }
    AppKit.NSAnimationContext.runAnimationGroup({ context in
        context.allowsImplicitAnimation = true
        changes()
    }, completionHandler: completion)
}
#endif

// MARK: - NSViewRepresentable

/// Context passed to NSViewRepresentable lifecycle methods.
public struct NSViewRepresentableContext<Representable: NSViewRepresentable>: @unchecked Sendable {
    public let coordinator: Representable.Coordinator
    public var environment: EnvironmentValues
    public var transaction: Transaction

    public init(coordinator: Representable.Coordinator, environment: EnvironmentValues = EnvironmentValues(), transaction: Transaction = Transaction()) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
    }
}

#if os(macOS)
public extension NSViewRepresentableContext {
    /// Makes changes to the view that go with the animation of the update, or at once when it has none
    /// (`SwiftUI.NSViewRepresentableContext.animate(changes:completion:)`).
    @MainActor @preconcurrency func animate(changes: () -> Void, completion: (() -> Void)? = nil) {
        _animate(with: transaction, changes: changes, completion: completion)
    }
}
#endif

public extension NSViewRepresentableContext where Representable.Coordinator == Void {
    init(environment: EnvironmentValues = EnvironmentValues(), transaction: Transaction = Transaction()) {
        self.init(coordinator: (), environment: environment, transaction: transaction)
    }
}

/// A wrapper that presents an AppKit NSView in SwiftUI.
@MainActor @preconcurrency public protocol NSViewRepresentable: View {
    associatedtype NSViewType: AnyObject
    associatedtype Coordinator = Void

    typealias Context = NSViewRepresentableContext<Self>

    @MainActor @preconcurrency func makeNSView(context: Context) -> NSViewType
    @MainActor @preconcurrency func updateNSView(_ nsView: NSViewType, context: Context)
    @MainActor @preconcurrency static func dismantleNSView(_ nsView: NSViewType, coordinator: Coordinator)
    @MainActor @preconcurrency func makeCoordinator() -> Coordinator
    @MainActor @preconcurrency func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSViewType, context: Context) -> CGSize?
}

nonisolated public extension NSViewRepresentable {
    @MainActor static func dismantleNSView(_ nsView: NSViewType, coordinator: Coordinator) {}

    @MainActor func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSViewType, context: Context) -> CGSize? {
        nil
    }

    var body: AnyView {
        #if os(macOS)
        return AnyView(_PlatformViewPrimitive(self) { given in
            // The hierarchy is made on the main thread.
            nonisolated(unsafe) let (view, environment) = (self, given)
            return MainActor.assumeIsolated { _HostedViewRepresentable(view, environment: environment) }
        })
        #elseif os(Windows)
        return AnyView(_PlatformViewPrimitive(self) { given in
            // The hierarchy is made on the main thread.
            nonisolated(unsafe) let (view, environment) = (self, given)
            return MainActor.assumeIsolated { _HostedViewRepresentable(view, environment: environment) }
        })
        #else
        return AnyView(EmptyView())
        #endif
    }
}

nonisolated public extension NSViewRepresentable where Coordinator == Void {
    @MainActor func makeCoordinator() -> Coordinator {
        ()
    }
}

// MARK: - NSViewControllerRepresentable

/// Context passed to NSViewControllerRepresentable lifecycle methods.
public struct NSViewControllerRepresentableContext<Representable: NSViewControllerRepresentable>: @unchecked Sendable {
    public let coordinator: Representable.Coordinator
    public var environment: EnvironmentValues
    public var transaction: Transaction

    public init(coordinator: Representable.Coordinator, environment: EnvironmentValues = EnvironmentValues(), transaction: Transaction = Transaction()) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
    }
}

#if os(macOS)
public extension NSViewControllerRepresentableContext {
    /// Makes changes to the view that go with the animation of the update, or at once when it has none
    /// (`SwiftUI.NSViewControllerRepresentableContext.animate(changes:completion:)`).
    @MainActor @preconcurrency func animate(changes: () -> Void, completion: (() -> Void)? = nil) {
        _animate(with: transaction, changes: changes, completion: completion)
    }
}
#endif

public extension NSViewControllerRepresentableContext where Representable.Coordinator == Void {
    init(environment: EnvironmentValues = EnvironmentValues(), transaction: Transaction = Transaction()) {
        self.init(coordinator: (), environment: environment, transaction: transaction)
    }
}

/// A wrapper that presents an AppKit NSViewController in SwiftUI.
@MainActor @preconcurrency public protocol NSViewControllerRepresentable: View {
    associatedtype NSViewControllerType: AnyObject
    associatedtype Coordinator = Void

    typealias Context = NSViewControllerRepresentableContext<Self>

    @MainActor @preconcurrency func makeNSViewController(context: Context) -> NSViewControllerType
    @MainActor @preconcurrency func updateNSViewController(_ nsViewController: NSViewControllerType, context: Context)
    @MainActor @preconcurrency static func dismantleNSViewController(_ nsViewController: NSViewControllerType, coordinator: Coordinator)
    @MainActor @preconcurrency func makeCoordinator() -> Coordinator
    @MainActor @preconcurrency func sizeThatFits(_ proposal: ProposedViewSize, nsViewController: NSViewControllerType, context: Context) -> CGSize?
}

nonisolated public extension NSViewControllerRepresentable {
    @MainActor static func dismantleNSViewController(_ nsViewController: NSViewControllerType, coordinator: Coordinator) {}

    @MainActor func sizeThatFits(_ proposal: ProposedViewSize, nsViewController: NSViewControllerType, context: Context) -> CGSize? {
        nil
    }

    var body: AnyView {
        #if os(macOS)
        return AnyView(_PlatformViewPrimitive(self) { given in
            // The hierarchy is made on the main thread.
            nonisolated(unsafe) let (view, environment) = (self, given)
            return MainActor.assumeIsolated { _HostedViewControllerRepresentable(view, environment: environment) }
        })
        #elseif os(Windows)
        return AnyView(_PlatformViewPrimitive(self) { given in
            // The hierarchy is made on the main thread.
            nonisolated(unsafe) let (view, environment) = (self, given)
            return MainActor.assumeIsolated { _HostedViewControllerRepresentable(view, environment: environment) }
        })
        #else
        return AnyView(EmptyView())
        #endif
    }
}

nonisolated public extension NSViewControllerRepresentable where Coordinator == Void {
    @MainActor func makeCoordinator() -> Coordinator {
        ()
    }
}

// MARK: - NSGestureRecognizerRepresentable

/// Coordinate space converter for NSGestureRecognizerRepresentable.
public struct NSGestureRecognizerRepresentableCoordinateSpaceConverter: Sendable {
    public init() {}

    public func location(in coordinateSpace: AnyHashable) -> CGPoint {
        .zero
    }
}

/// Context passed to NSGestureRecognizerRepresentable lifecycle methods.
public struct NSGestureRecognizerRepresentableContext<Representable: NSGestureRecognizerRepresentable>: @unchecked Sendable {
    public let coordinator: Representable.Coordinator
    public var environment: EnvironmentValues
    public var transaction: Transaction
    public var coordinateSpaceConverter: NSGestureRecognizerRepresentableCoordinateSpaceConverter

    public init(
        coordinator: Representable.Coordinator,
        environment: EnvironmentValues = EnvironmentValues(),
        transaction: Transaction = Transaction(),
        coordinateSpaceConverter: NSGestureRecognizerRepresentableCoordinateSpaceConverter = NSGestureRecognizerRepresentableCoordinateSpaceConverter()
    ) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
        self.coordinateSpaceConverter = coordinateSpaceConverter
    }
}

public extension NSGestureRecognizerRepresentableContext where Representable.Coordinator == Void {
    init(
        environment: EnvironmentValues = EnvironmentValues(),
        transaction: Transaction = Transaction(),
        coordinateSpaceConverter: NSGestureRecognizerRepresentableCoordinateSpaceConverter = NSGestureRecognizerRepresentableCoordinateSpaceConverter()
    ) {
        self.init(coordinator: (), environment: environment, transaction: transaction, coordinateSpaceConverter: coordinateSpaceConverter)
    }
}

/// A wrapper that presents an AppKit NSGestureRecognizer in SwiftUI.
@MainActor @preconcurrency public protocol NSGestureRecognizerRepresentable {
    associatedtype NSGestureRecognizerType: AnyObject
    associatedtype Coordinator = Void

    typealias Context = NSGestureRecognizerRepresentableContext<Self>

    func makeNSGestureRecognizer(context: Context) -> NSGestureRecognizerType
    func updateNSGestureRecognizer(_ nsGestureRecognizer: NSGestureRecognizerType, context: Context)
    static func dismantleNSGestureRecognizer(_ nsGestureRecognizer: NSGestureRecognizerType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
}

nonisolated public extension NSGestureRecognizerRepresentable {
    static func dismantleNSGestureRecognizer(_ nsGestureRecognizer: NSGestureRecognizerType, coordinator: Coordinator) {}
}

nonisolated public extension NSGestureRecognizerRepresentable where Coordinator == Void {
    func makeCoordinator() -> Coordinator {
        ()
    }
}

// MARK: - UIGestureRecognizerRepresentable

/// Coordinate space converter for UIGestureRecognizerRepresentable.
public struct UIGestureRecognizerRepresentableCoordinateSpaceConverter: Sendable {
    public init() {}

    public func location(in coordinateSpace: AnyHashable) -> CGPoint {
        .zero
    }
}

/// Context passed to UIGestureRecognizerRepresentable lifecycle methods.
public struct UIGestureRecognizerRepresentableContext<Representable: UIGestureRecognizerRepresentable>: @unchecked Sendable {
    public let coordinator: Representable.Coordinator
    public var environment: EnvironmentValues
    public var transaction: Transaction
    public var coordinateSpaceConverter: UIGestureRecognizerRepresentableCoordinateSpaceConverter

    public init(
        coordinator: Representable.Coordinator,
        environment: EnvironmentValues = EnvironmentValues(),
        transaction: Transaction = Transaction(),
        coordinateSpaceConverter: UIGestureRecognizerRepresentableCoordinateSpaceConverter = UIGestureRecognizerRepresentableCoordinateSpaceConverter()
    ) {
        self.coordinator = coordinator
        self.environment = environment
        self.transaction = transaction
        self.coordinateSpaceConverter = coordinateSpaceConverter
    }
}

public extension UIGestureRecognizerRepresentableContext where Representable.Coordinator == Void {
    init(
        environment: EnvironmentValues = EnvironmentValues(),
        transaction: Transaction = Transaction(),
        coordinateSpaceConverter: UIGestureRecognizerRepresentableCoordinateSpaceConverter = UIGestureRecognizerRepresentableCoordinateSpaceConverter()
    ) {
        self.init(coordinator: (), environment: environment, transaction: transaction, coordinateSpaceConverter: coordinateSpaceConverter)
    }
}

/// A wrapper that presents a UIKit UIGestureRecognizer in SwiftUI.
public protocol UIGestureRecognizerRepresentable {
    associatedtype UIGestureRecognizerType: AnyObject
    associatedtype Coordinator = Void

    typealias Context = UIGestureRecognizerRepresentableContext<Self>

    func makeUIGestureRecognizer(context: Context) -> UIGestureRecognizerType
    func updateUIGestureRecognizer(_ uiGestureRecognizer: UIGestureRecognizerType, context: Context)
    static func dismantleUIGestureRecognizer(_ uiGestureRecognizer: UIGestureRecognizerType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
}

public extension UIGestureRecognizerRepresentable {
    static func dismantleUIGestureRecognizer(_ uiGestureRecognizer: UIGestureRecognizerType, coordinator: Coordinator) {}
}

public extension UIGestureRecognizerRepresentable where Coordinator == Void {
    func makeCoordinator() -> Coordinator {
        ()
    }
}
