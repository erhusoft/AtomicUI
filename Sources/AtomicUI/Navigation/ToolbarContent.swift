import AtomicCore

// MARK: - ToolbarRole

/// The role assigned to a toolbar (`SwiftUI.ToolbarRole`).
public struct ToolbarRole: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarRole(rawValue: "automatic")
    public static let navigationStack = ToolbarRole(rawValue: "navigationStack")
    public static let browser = ToolbarRole(rawValue: "browser")
    public static let editor = ToolbarRole(rawValue: "editor")
}

// MARK: - ToolbarTitleDisplayMode

/// The style used to display the title in a toolbar (`SwiftUI.ToolbarTitleDisplayMode`).
public struct ToolbarTitleDisplayMode: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarTitleDisplayMode(rawValue: "automatic")
    public static let inline = ToolbarTitleDisplayMode(rawValue: "inline")
    public static let inlineLarge = ToolbarTitleDisplayMode(rawValue: "inlineLarge")
    public static let large = ToolbarTitleDisplayMode(rawValue: "large")
}

// MARK: - ToolbarPlacement

/// The placement of a toolbar (`SwiftUI.ToolbarPlacement`).
public struct ToolbarPlacement: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarPlacement(rawValue: "automatic")
    public static let bottomBar = ToolbarPlacement(rawValue: "bottomBar")
    public static let windowToolbar = ToolbarPlacement(rawValue: "windowToolbar")
}

// MARK: - WindowToolbarStyle Protocol & Implementations

/// A style that applies standard appearance and interaction behavior to window toolbars (`SwiftUI.WindowToolbarStyle`).
public protocol WindowToolbarStyle: Sendable {}

/// The default window toolbar style (`SwiftUI.DefaultWindowToolbarStyle`).
public struct DefaultWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
}

/// A window toolbar style where the toolbar and titlebar are unified (`SwiftUI.UnifiedWindowToolbarStyle`).
public struct UnifiedWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
}

/// A compact unified window toolbar style (`SwiftUI.UnifiedCompactWindowToolbarStyle`).
public struct UnifiedCompactWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
}

/// An expanded window toolbar style (`SwiftUI.ExpandedWindowToolbarStyle`).
public struct ExpandedWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
}

// MARK: - ToolbarContent Protocol

/// A type that represents content that can be placed in a toolbar (`SwiftUI.ToolbarContent`).
public protocol ToolbarContent {
    associatedtype ToolbarBody: ToolbarContent

    @ToolbarContentBuilder var toolbarBody: Self.ToolbarBody { get }
}

// MARK: - CustomizableToolbarContent Protocol

/// A toolbar content item that can be customized by the user (`SwiftUI.CustomizableToolbarContent`).
public protocol CustomizableToolbarContent: ToolbarContent {
    var id: String { get }
}

// MARK: - EmptyToolbarContent

public struct _EmptyToolbarContent: ToolbarContent {
    public init() {}
    public var toolbarBody: _EmptyToolbarContent { self }
}

// MARK: - Tuple & Compound ToolbarContent

public struct _TupleToolbarContent<C0: ToolbarContent, C1: ToolbarContent>: ToolbarContent {
    public let c0: C0
    public let c1: C1

    public init(_ c0: C0, _ c1: C1) {
        self.c0 = c0
        self.c1 = c1
    }

    public var toolbarBody: _EmptyToolbarContent { _EmptyToolbarContent() }
}

// MARK: - ToolbarContentBuilder

/// A result builder that constructs toolbar contents (`SwiftUI.ToolbarContentBuilder`).
@resultBuilder
public struct ToolbarContentBuilder {
    public static func buildBlock() -> _EmptyToolbarContent {
        _EmptyToolbarContent()
    }

    public static func buildBlock<C: ToolbarContent>(_ content: C) -> C {
        content
    }

    public static func buildBlock<C0: ToolbarContent, C1: ToolbarContent>(_ c0: C0, _ c1: C1) -> _TupleToolbarContent<C0, C1> {
        _TupleToolbarContent(c0, c1)
    }

    public static func buildOptional<C: ToolbarContent>(_ component: C?) -> C? {
        component
    }
}

extension Optional: ToolbarContent where Wrapped: ToolbarContent {
    public var toolbarBody: _EmptyToolbarContent { _EmptyToolbarContent() }
}


