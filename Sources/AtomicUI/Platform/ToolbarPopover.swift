#if os(macOS)
import AppKit

/// A popover presented from inside a window's toolbar: a transient `NSPopover` attached to the presenting view.
///
/// The panel a view draws over its window cannot leave the toolbar item that hosts the view, which is a few points
/// wide, and its click barrier does not reach beyond that item. The system popover attaches to the item with its
/// arrow, goes past the window's edges and closes when the pointer is pressed anywhere else, as SwiftUI's does.
private enum _ToolbarPopoverMetrics {
    /// The width SwiftUI gives a popover whose content does not size itself.
    static let defaultWidth = 300.0
}

struct _ToolbarPopover<Panel: View>: ViewModifier {
    @MainActor final class Coordinator: NSObject, AppKit.NSPopoverDelegate {
        let anchor = AnchorView()
        let popover = AppKit.NSPopover()
        var hosting: NSHostingView<AnyView>?
        var closing = false

        override init() {
            super.init()
            anchor.coordinator = self
            popover.behavior = .transient
            popover.delegate = self
        }

        func update(_ modifier: _ToolbarPopover<Panel>) {
            nonisolated(unsafe) let presented = modifier.isPresented
            if presented.wrappedValue {
                let content = AnyView(modifier.panel()
                    .padding(12)
                    .environment(\._isSceneRoot, false)
                    .environment(\.dismiss, DismissAction { presented.wrappedValue = false }))
                if let hosting {
                    hosting.rootView = content
                    fit(hosting)
                    return
                }
                let hosting = NSHostingView(rootView: content)
                self.hosting = hosting
                fit(hosting)
                let controller = AppKit.NSViewController()
                popover.contentViewController = controller
                controller.view = hosting
                guard let view = anchor.superview, anchor.window != nil else { return }
                popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
            } else if popover.isShown, !closing {
                closing = true
                popover.close()
                closing = false
            }
        }

        private func fit(_ hosting: NSHostingView<AnyView>) {
            var size = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
            // A scroll view measures next to nothing without a size proposed to it, as its content is what sizes it.
            if size.width < 120 || size.height < 60 {
                size = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: _ToolbarPopoverMetrics.defaultWidth, height: nil))
            }
            let height = max(80, ceil(size.height))
            let width = max(180, ceil(size.width))
            hosting.frame = AppKit.NSRect(x: 0, y: 0, width: width, height: height)
            popover.contentSize = AppKit.NSSize(width: width, height: height)
        }

        func popoverDidClose(_ notification: Notification) {
            guard !closing, let isPresented = anchor.isPresented else { return }
            if isPresented.wrappedValue { isPresented.wrappedValue = false }
        }
    }

    /// Fills the presenting view behind it and gives the popover the place to attach to; the clicks pass through.
    @MainActor final class AnchorView: AppKit.NSView {
        lazy var coordinator = Coordinator()
        var isPresented: Binding<Bool>?

        override func hitTest(_ point: AppKit.NSPoint) -> AppKit.NSView? { nil }
    }

    private struct Anchor: NSViewRepresentable {
        let owner: _ToolbarPopover<Panel>

        func makeNSView(context: Context) -> AnchorView { AnchorView() }

        func updateNSView(_ nsView: AnchorView, context: Context) {
            // `updateNSView` runs on the main thread; the view values are only read there.
            nonisolated(unsafe) let modifier = owner
            MainActor.assumeIsolated {
                nsView.isPresented = modifier.isPresented
                nsView.coordinator.update(modifier)
            }
        }
    }

    let isPresented: Binding<Bool>
    let panel: () -> Panel

    nonisolated func body(content: Content) -> some View {
        content.background(Anchor(owner: self))
    }
}
#endif
