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

/// An AppKit view that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingView`).
@MainActor
open class NSHostingView<Content: View>: @unchecked Sendable {
    public var rootView: Content

    public init(rootView: Content) {
        self.rootView = rootView
    }
}

/// An AppKit view controller that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingController`).
@MainActor
open class NSHostingController<Content: View>: @unchecked Sendable {
    public var rootView: Content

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
