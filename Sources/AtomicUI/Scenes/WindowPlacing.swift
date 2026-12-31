import struct AtomicGraphics.CGPoint
import struct AtomicGraphics.CGRect
import struct AtomicGraphics.CGSize
import AtomicCore
#if os(macOS)
import AppKit
#endif

/// The screen a window goes to (`SwiftUI.DisplayProxy`). Its rectangles have their origin at the top left corner.
public struct DisplayProxy: Sendable, Equatable {
    /// The whole screen.
    public var bounds: AtomicGraphics.CGRect.PlatformValue = .zero
    /// The part that the menu bar and the Dock leave free.
    public var visibleRect: AtomicGraphics.CGRect.PlatformValue = .zero

    public init() {}

    /// The room that the menu bar and the Dock take.
    public var safeAreaInsets: EdgeInsets {
        EdgeInsets(top: visibleRect.minY - bounds.minY, leading: visibleRect.minX - bounds.minX,
                   bottom: bounds.maxY - visibleRect.maxY, trailing: bounds.maxX - visibleRect.maxX)
    }
}

/// What is known when a window is placed (`SwiftUI.WindowPlacementContext`).
public struct WindowPlacementContext: Sendable {
    public var defaultDisplay = DisplayProxy()

    public init() {}
}

/// Where a window goes and the size it has (`SwiftUI.WindowPlacement`). What is not said stays as it was.
public struct WindowPlacement: Sendable {
    var x: CGFloat?
    var y: CGFloat?
    /// The place in the screen, instead of a point.
    var unit: UnitPoint?
    var width: CGFloat?
    var height: CGFloat?

    public init(_ position: AtomicGraphics.CGPoint.PlatformValue? = nil, size: AtomicGraphics.CGSize.PlatformValue? = nil) {
        x = position.map { $0.x }
        y = position.map { $0.y }
        width = size.map { $0.width }
        height = size.map { $0.height }
    }

    public init(_ position: UnitPoint, size: AtomicGraphics.CGSize.PlatformValue? = nil) {
        self.init(size: size)
        unit = position
    }

    public init(_ position: UnitPoint, width: CGFloat? = nil, height: CGFloat? = nil) {
        self.init(x: nil, y: nil, width: width, height: height)
        unit = position
    }

    public init(x: CGFloat? = nil, y: CGFloat? = nil, width: CGFloat? = nil, height: CGFloat? = nil) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// The content of a window being placed, which can be measured (`SwiftUI.WindowLayoutRoot`).
public struct WindowLayoutRoot: _RemoveGlobalActorIsolation, View {
    var measure: (@MainActor (ProposedLayoutSize) -> AtomicGraphics.CGSize)?

    public init() {}

    /// The size the content takes for a proposal.
    @MainActor @preconcurrency public func sizeThatFits(_ proposal: ProposedLayoutSize) -> AtomicGraphics.CGSize.PlatformValue {
        (measure?(proposal) ?? .zero).platformValue
    }

    public var body: some View { EmptyView() }
}

/// The size a window takes when it is zoomed (`SwiftUI.WindowIdealSize`).
public struct WindowIdealSize: Sendable, Hashable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    public static let automatic = WindowIdealSize(width: -1, height: -1)
    /// All the room of the screen.
    public static let maximum = WindowIdealSize(width: .infinity, height: .infinity)
    /// The ideal size of the content.
    public static let fitToContent = WindowIdealSize(width: 0, height: 0)
}

#if os(macOS)
/// Places windows with what a scene says of them.
@MainActor enum _WindowPlacing {
    typealias Placement = @MainActor (WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement

    /// The frame of a window with a placement, in the coordinates of AppKit.
    static func frame(of window: AppKit.NSWindow, for placement: Placement) -> NSRect {
        guard let screen = window.screen ?? AppKit.NSScreen.main else { return window.frame }
        // Seen from the top left corner of the screen.
        let area = screen.frame, free = screen.visibleFrame
        var context = WindowPlacementContext()
        context.defaultDisplay.bounds = NSRect(x: 0, y: 0, width: area.width, height: area.height)
        context.defaultDisplay.visibleRect = NSRect(x: free.minX - area.minX, y: area.maxY - free.maxY,
                                                    width: free.width, height: free.height)
        var root = WindowLayoutRoot()
        if let content = window.contentView as? any _FittingView {
            root.measure = { proposal in
                let size = content._fittingSize(proposal)
                return AtomicGraphics.CGSize(width: size.width, height: size.height)
            }
        }
        let made = placement(root, context)
        var content = window.contentRect(forFrameRect: window.frame).size
        if let width = made.width, width.isFinite { content.width = width }
        if let height = made.height, height.isFinite { content.height = height }
        let size = window.frameRect(forContentRect: NSRect(origin: .zero, size: content)).size
        var origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - size.height)
        if let unit = made.unit {
            origin = NSPoint(x: free.minX + (free.width - size.width) * unit.x,
                             y: free.minY + (free.height - size.height) * (1 - unit.y))
        }
        if let x = made.x { origin.x = area.minX + x }
        if let y = made.y { origin.y = area.maxY - y - size.height }
        return NSRect(origin: origin, size: size)
    }

    static func place(_ window: AppKit.NSWindow, as placement: Placement) {
        window.setFrame(frame(of: window, for: placement), display: false)
    }

    static func zoom(_ window: AppKit.NSWindow, to placement: @escaping Placement) {
        _WindowDelegate.of(window)?.placement = placement
    }
}

private nonisolated(unsafe) var windowDelegateKey = 0

/// Tells a window where to go when it is zoomed and how it looks when it fills the screen. The rest is for the delegate
/// it had.
final class _WindowDelegate: NSObject, AppKit.NSWindowDelegate {
    var placement: _WindowPlacing.Placement?
    /// Whether the toolbar only shows with the pointer at the top of the screen.
    var hidesToolbarInFullScreen = false
    private nonisolated(unsafe) weak var next: (any AppKit.NSWindowDelegate)?

    private init(next: (any AppKit.NSWindowDelegate)?) { self.next = next }

    /// That of a window, made when it has none unless there is no need.
    @MainActor static func of(_ window: AppKit.NSWindow, ifNeeded isNeeded: Bool = true) -> _WindowDelegate? {
        if let made = objc_getAssociatedObject(window, &windowDelegateKey) as? _WindowDelegate { return made }
        guard isNeeded else { return nil }
        let delegate = _WindowDelegate(next: window.delegate)
        window.delegate = delegate
        objc_setAssociatedObject(window, &windowDelegateKey, delegate, .OBJC_ASSOCIATION_RETAIN)
        return delegate
    }

    func windowWillUseStandardFrame(_ window: AppKit.NSWindow, defaultFrame newFrame: NSRect) -> NSRect {
        if let placement { return _WindowPlacing.frame(of: window, for: placement) }
        return next?.windowWillUseStandardFrame?(window, defaultFrame: newFrame) ?? newFrame
    }

    func window(_ window: AppKit.NSWindow, willUseFullScreenPresentationOptions proposed: AppKit.NSApplication.PresentationOptions)
        -> AppKit.NSApplication.PresentationOptions {
        let options = next?.window?(window, willUseFullScreenPresentationOptions: proposed) ?? proposed
        return hidesToolbarInFullScreen ? options.union([.autoHideToolbar, .autoHideMenuBar, .fullScreen]) : options
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || next?.responds(to: selector) == true
    }

    override func forwardingTarget(for selector: Selector!) -> Any? { next }
}
#elseif os(Windows)
import AtomicKit

/// Places windows with what a scene says of them, in top-left screen coordinates of Windows.
@MainActor enum _WindowPlacing {
    typealias Placement = @MainActor (WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement

    static func frame(of window: AtomicKit.NSWindow, for placement: Placement) -> NSRect {
        let screen = window.screen ?? NSScreen()
        let area = screen.frame, free = screen.visibleFrame
        var context = WindowPlacementContext()
        context.defaultDisplay.bounds = AtomicGraphics.CGRect(x: 0, y: 0, width: area.width, height: area.height).platformValue
        context.defaultDisplay.visibleRect = AtomicGraphics.CGRect(
            x: free.minX - area.minX, y: free.minY - area.minY, width: free.width, height: free.height
        ).platformValue
        var root = WindowLayoutRoot()
        if let content = window.contentView as? any _FittingView {
            root.measure = { proposal in
                let size = content._fittingSize(proposal)
                return AtomicGraphics.CGSize(width: size.width, height: size.height)
            }
        }
        let made = placement(root, context)
        let current = window.frame
        var size = current.size
        if let width = made.width, width.isFinite { size.width = width }
        if let height = made.height, height.isFinite { size.height = height }
        var origin = current.origin
        if let unit = made.unit {
            origin = NSPoint(x: free.minX + (free.width - size.width) * unit.x,
                             y: free.minY + (free.height - size.height) * unit.y)
        }
        if let x = made.x { origin.x = area.minX + x }
        if let y = made.y { origin.y = area.minY + y }
        return NSRect(origin: origin, size: size)
    }

    static func place(_ window: AtomicKit.NSWindow, as placement: Placement) {
        window.setFrame(frame(of: window, for: placement), display: false)
    }
}
#endif
