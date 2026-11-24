import Foundation
import SAGCore

// MARK: - AccessibilityRotorContent Protocol

/// Protocol representing content within an accessibility rotor (`SwiftUI.AccessibilityRotorContent`).
public protocol _AccessibilityRotorContentProtocol {}

// MARK: - Testing Protocols

/// A view that defines animatable content for UI testing (`SwiftUI._AnimatableView`).
public protocol _AnimatableView: View {}

/// An internal interface for running performance tests (`SwiftUI._PerformanceTest`).
public protocol _PerformanceTest {
    var testName: String { get }
    func run()
}

/// An internal interface for running declarative view tests (`SwiftUI._ViewTest`).
public protocol _ViewTest {
    var testName: String { get }
    func run()
}

// MARK: - Enums

/// An internal identified tree of views (`SwiftUI._IdentifiedViewTree`).
public enum _IdentifiedViewTree: Sendable, Equatable, Hashable {
    case empty
    case tree(String)
}

/// Internal application wrapper enumeration (`SwiftUI.__App`).
public enum __App: Sendable, Equatable, Hashable {
    case `default`
    case custom(String)
}

// MARK: - NSHosting Family (Classes)

#if os(Windows)
import WinAppKit
#else
import AppKit
#endif
@_spi(Host) import SAGCore

/// An AppKit view that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingView`).
@MainActor
open class NSHostingView<Content: View>: NSView, @unchecked Sendable {
    public var rootView: Content {
        didSet {
            rendererHost?.invalidateProperties(.rootView, mayDeferUpdate: false)
            #if canImport(Darwin)
            needsLayout = true
            #endif
        }
    }

    private var rendererHost: HeadlessViewRenderer?

    public init(rootView: Content) {
        self.rootView = rootView
        super.init(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        setupHost()
    }

    #if canImport(Darwin)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    #endif

    public override init(frame: NSRect) {
        fatalError("init(frame:) has not been implemented. Use init(rootView:)")
    }

    private func setupHost() {
        let graphHost = GraphHost()
        self.rendererHost = HeadlessViewRenderer(host: graphHost)
    }

    #if canImport(Darwin)
    open override func layout() {
        super.layout()
        _ = rendererHost?.render(at: Time(seconds: 0)) { _ in }
    }
    #else
    open func layout() {
        _ = rendererHost?.render(at: Time(seconds: 0)) { _ in }
    }
    #endif

    #if canImport(Darwin)
    open override var fittingSize: NSSize {
        NSSize(width: frame.size.width, height: frame.size.height)
    }

    open override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
    }

    open override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
    }

    open override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
    }

    open override func keyDown(with event: NSEvent) {
        super.keyDown(with: event)
    }

    open override func keyUp(with event: NSEvent) {
        super.keyUp(with: event)
    }
    #else
    open var fittingSize: NSSize {
        NSSize(width: frame.size.width, height: frame.size.height)
    }

    open override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
    }

    open override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
    }

    open override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
    }

    open override func keyDown(with event: NSEvent) {
        super.keyDown(with: event)
    }

    open override func keyUp(with event: NSEvent) {
        super.keyUp(with: event)
    }
    #endif
}

/// An AppKit view controller that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingController`).
@MainActor
open class NSHostingController<Content: View>: @unchecked Sendable {
    public var rootView: Content
    public private(set) lazy var view: NSHostingView<Content> = NSHostingView(rootView: rootView)

    public init(rootView: Content) {
        self.rootView = rootView
    }
}

/// An AppKit menu item/menu that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingMenu`).
@MainActor
open class NSHostingMenu<Content: View>: @unchecked Sendable {
    public var rootView: Content

    public init(rootView: Content) {
        self.rootView = rootView
    }
}

/// Representation of an AppKit scene hosted in SwiftUI (`SwiftUI.NSHostingSceneRepresentation`).
@MainActor
open class NSHostingSceneRepresentation: @unchecked Sendable {
    public init() {}
}
