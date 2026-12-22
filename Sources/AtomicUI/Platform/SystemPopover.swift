#if os(macOS)
import AppKit

private enum _SystemPopoverMetrics {
    /// The width SwiftUI gives a popover whose content does not size itself.
    static let defaultWidth = 300.0
    static let minimumWidth = 180.0
    static let minimumHeight = 80.0
}

/// A popover on macOS: the system's transient `NSPopover`, attached to the presenting view with its arrow.
///
/// It goes past the window's edges, closes when the pointer is pressed anywhere else or when Escape is pressed, and
/// follows the view it is attached to when the window moves or resizes.
struct _SystemPopover<Panel: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let panel: () -> Panel
    let anchor: PopoverAttachmentAnchor
    let edge: Edge?
    let isDark: Bool

    func body(content: Content) -> some View {
        content.background(_PopoverAnchor(owner: self))
    }

    /// The part of the presenting view the popover attaches to, in the view's own coordinates.
    fileprivate func positioningRect(in frame: AppKit.NSRect) -> AppKit.NSRect {
        switch anchor {
        case .rect(let rect) where rect == .zero: frame
        case .rect(let rect):
            // Layout coordinates count down from the top; the view's count up from the bottom.
            AppKit.NSRect(x: frame.minX + rect.origin.x, y: frame.maxY - rect.origin.y - rect.height,
                          width: rect.width, height: rect.height)
        case .point(let point):
            AppKit.NSRect(x: frame.minX + point.x * frame.width, y: frame.maxY - point.y * frame.height, width: 0, height: 0)
        }
    }
}

/// Where the popover goes: on the side of the view the arrow's edge names, below it when none is named.
private func _systemPopoverEdge(_ edge: Edge?) -> AppKit.NSRectEdge {
    switch edge {
    case .top: .maxY
    case .bottom: .minY
    case .leading: .maxX
    case .trailing: .minX
    case nil: .minY
    }
}

/// Fills the presenting view behind it and gives the popover the place to attach to; the clicks pass through.
private struct _PopoverAnchor<Panel: View>: NSViewRepresentable {
    let owner: _SystemPopover<Panel>

    func makeNSView(context: Context) -> _PopoverAnchorView { _PopoverAnchorView() }

    func updateNSView(_ nsView: _PopoverAnchorView, context: Context) {
        // `updateNSView` runs on the main thread; the view values are only read there.
        nonisolated(unsafe) let modifier = owner
        MainActor.assumeIsolated {
            nsView.isPresented = modifier.isPresented
            nsView.coordinator.attach(to: nsView)
            nsView.coordinator.update(modifier)
        }
    }
}

@MainActor final class _PopoverAnchorView: AppKit.NSView {
    var isPresented: Binding<Bool>?
    let coordinator = _SystemPopoverCoordinator()

    override func hitTest(_ point: AppKit.NSPoint) -> AppKit.NSView? { nil }
}

@MainActor final class _SystemPopoverCoordinator: NSObject, NSPopoverDelegate {
    let popover = AppKit.NSPopover()
    var hosting: NSHostingView<AnyView>?
    /// True while the coordinator closes the popover itself, so that the closing is not reported as the user's.
    var closing = false
    var shown = false

    override init() {
        super.init()
        popover.behavior = .transient
        popover.delegate = self
    }

    func update<Panel: View>(_ modifier: _SystemPopover<Panel>) {
        nonisolated(unsafe) let presented = modifier.isPresented
        if presented.wrappedValue {
            let content = AnyView(modifier.panel()
                .padding(12)
                .environment(\._isSceneRoot, false)
                .environment(\.dismiss, DismissAction { presented.wrappedValue = false }))
            if let hosting {
                // The content changes while it is shown, as the toggles of the panel are pressed.
                hosting.rootView = content
                fit(hosting)
            } else {
                let hosting = NSHostingView(rootView: content)
                hosting.appearance = AppKit.NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
                self.hosting = hosting
                fit(hosting)
                let controller = AppKit.NSViewController()
                controller.view = hosting
                popover.contentViewController = controller
            }
            // Shown once per turn of the binding: it may have been closed and be asked for again.
            guard !shown, let anchor = anchorView, let source = anchor.superview, anchor.window != nil else { return }
            popover.show(relativeTo: modifier.positioningRect(in: anchor.frame), of: source,
                         preferredEdge: _systemPopoverEdge(modifier.edge))
            shown = true
        } else if shown, !closing {
            closing = true
            popover.close()
            closing = false
            shown = false
        }
    }

    private weak var anchorView: _PopoverAnchorView?

    func attach(to anchor: _PopoverAnchorView) { anchorView = anchor }

    private func fit(_ hosting: NSHostingView<AnyView>) {
        var size = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        // A scroll view measures next to nothing without a size proposed to it, as its content is what sizes it.
        if size.width < 120 || size.height < 60 {
            size = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: _SystemPopoverMetrics.defaultWidth, height: nil))
        }
        let height = max(_SystemPopoverMetrics.minimumHeight, ceil(size.height))
        let width = max(_SystemPopoverMetrics.minimumWidth, ceil(size.width))
        hosting.frame = AppKit.NSRect(x: 0, y: 0, width: width, height: height)
        popover.contentSize = AppKit.NSSize(width: width, height: height)
    }

    func popoverDidClose(_ notification: Notification) {
        shown = false
        guard !closing, let isPresented = anchorView?.isPresented else { return }
        if isPresented.wrappedValue { isPresented.wrappedValue = false }
    }
}
#endif
