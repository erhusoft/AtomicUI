#if canImport(AppKit)
import AppKit
import AtomicKit
typealias _PopoverHostView = AppKit.NSView
typealias _PopoverApplication = AppKit.NSApplication
/// The rect of the presenting view, as the popover of AtomicKit asks for it.
func _popoverRect(_ rect: LayoutRect) -> AtomicKit.NSRect {
    AtomicKit.NSRect(x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height)
}
/// The size the popover keeps, as the sizes of the system say it.
func _popoverSize(_ size: AtomicKit.NSSize) -> Foundation.NSSize {
    Foundation.NSSize(width: size.width, height: size.height)
}
#elseif os(Windows)
import AtomicKit
typealias _PopoverHostView = NSView
typealias _PopoverApplication = NSApplication
/// The rect of the presenting view, as the popover of AtomicKit asks for it.
func _popoverRect(_ rect: LayoutRect) -> NSRect {
    NSRect(x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height)
}
/// The size the popover keeps, as the sizes of the system say it.
func _popoverSize(_ size: NSSize) -> NSSize { size }
#endif
import Foundation
@_spi(Host) import AtomicCore

// A transient popover of the system, attached to the view that presents it with its arrow. There is one code for every
// system: the popover of AtomicKit shows it, on the Mac over the one of AppKit and on Windows over its own bubble.

private enum _SystemPopoverMetrics {
    /// What SwiftUI gives a popover where its content asks for nothing and takes all there is, as a list does.
    static let openLength = 250.0
}

/// A popover of the system: a transient popover, attached to the presenting view with its arrow.
///
/// It goes past the window's edges, closes when the pointer is pressed anywhere else or when Escape is pressed, and
/// follows the view it is attached to when the window moves or resizes.
struct _SystemPopover<Panel: View>: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce, @unchecked Sendable {
    let isPresented: Binding<Bool>
    let panel: () -> Panel
    let anchor: PopoverAttachmentAnchor
    let edge: Edge?
    let isDark: Bool

    @Environment(\._systemPopoverHost) private var host
    @State private var attachment = _SystemPopoverAttachment()

    private struct Placement: Equatable {
        let frame: LayoutRect
        let isPresented: Bool
        let isDark: Bool
        /// Goes up each time the view is evaluated, as what the popover shows may be other.
        let revision: Int
    }

    func body(content: Content) -> some View {
        let presented = isPresented.wrappedValue
        let host = host
        let attachment = attachment
        let owner = self
        attachment.revision += 1
        let revision = attachment.revision
        return content._onGeometry(for: Placement.self) {
            Placement(frame: $0.frameInRoot, isPresented: presented, isDark: isDark, revision: revision)
        } action: { placement in
            MainActor.assumeIsolated {
                guard let source = host?.view else { return }
                attachment.update(owner, frame: placement.frame, in: source)
            }
        }
        .onDisappear {
            MainActor.assumeIsolated { attachment.remove() }
        }
    }

    /// The part of the presenting view the popover attaches to, in the coordinates of the view that hosts it, which
    /// count down from the top as the layout does.
    fileprivate func positioningRect(in frame: LayoutRect) -> LayoutRect {
        switch anchor {
        case .rect(let source):
            return source._part(of: frame)
        case .point(let point):
            return LayoutRect(x: frame.origin.x + point.x * frame.width, y: frame.origin.y + point.y * frame.height, width: 0, height: 0)
        }
    }
}

/// Where the popover goes: the side of it where its arrow is, as SwiftUI names them, so that an arrow on its top opens
/// it under the view, and one on its bottom, or none, over it.
private func _systemPopoverEdge(_ edge: Edge?) -> AtomicKit.NSPopover.ArrowEdge? {
    switch edge {
    case .top: .top
    case .bottom: .bottom
    case .leading: .leading
    case .trailing: .trailing
    case nil: nil
    }
}

/// What the view keeps of its popover: the coordinator that shows it, which the view finds again each time it is
/// measured.
private final class _SystemPopoverAttachment: @unchecked Sendable {
    var revision = 0
    @MainActor lazy var coordinator = _SystemPopoverCoordinator()

    @MainActor func update<Panel: View>(_ owner: _SystemPopover<Panel>, frame: LayoutRect, in source: _PopoverHostView) {
        coordinator.update(owner, frame: frame, in: source)
    }

    @MainActor func remove() {
        coordinator.detach()
    }
}

@MainActor final class _SystemPopoverCoordinator: NSObject, AtomicKit.NSPopoverDelegate {
    let popover = AtomicKit.NSPopover()
    var hosting: NSHostingView<AnyView>?
    /// True while the coordinator closes the popover itself, so that the closing is not reported as the user's.
    private var closing = false
    private var shown = false
    private var isPresented: Binding<Bool>?
    nonisolated(unsafe) private var waitObserver: (any NSObjectProtocol)?

    deinit {
        if let waitObserver { NotificationCenter.default.removeObserver(waitObserver) }
    }

    func update<Panel: View>(_ modifier: _SystemPopover<Panel>, frame: LayoutRect, in source: _PopoverHostView) {
        nonisolated(unsafe) let presented = modifier.isPresented
        isPresented = presented
        popover.behavior = .transient
        popover.delegate = self
        guard source.window != nil else {
            // The view may not be in its window yet (e.g. a toolbar item); retry when the app updates.
            waitForWindow(of: source) { [weak self, weak source] in
                guard let self, let source else { return }
                self.update(modifier, frame: frame, in: source)
            }
            return
        }
        stopWaiting()
        if presented.wrappedValue {
            let content = AnyView(_PresentedPanel(content: modifier.panel)
                .environment(\._isSceneRoot, false)
                .environment(\._usesWindowToolbar, false)
                .environment(\._isPresented, true)
                .environment(\.colorScheme, modifier.isDark ? .dark : .light)
                .environment(\.dismiss, DismissAction { presented.wrappedValue = false }))
            popover.appearance = AtomicKit.NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
            if shown, let hosting {
                hosting.rootView = content
                fit(hosting)
            } else {
                // Start a new presentation with fresh view state, including its initial scroll position.
                let hosting = NSHostingView(unsized: content)
                hosting.controlActivationWindow = source.window
                self.hosting = hosting
                popover.contentView = hosting
                fit(hosting)
                hosting.onIdealSize = { [weak self, weak hosting] _ in
                    // It is called while the views are laid out.
                    DispatchQueue.main.async {
                        guard let self, self.shown, let hosting, hosting === self.hosting else { return }
                        self.fit(hosting)
                    }
                }
            }
            // Once it is shown, this only follows the view it is attached to.
            let wasShown = shown
            popover.show(relativeTo: _popoverRect(modifier.positioningRect(in: frame)), of: source,
                         arrowEdge: _systemPopoverEdge(modifier.edge))
            shown = popover.isShown
            if shown, !wasShown {
                hosting?.renderPass()
                hosting?.focusFirstField()
            }
        } else if shown, !closing {
            closeFromBinding()
        }
    }

    func detach() {
        stopWaiting()
        closeFromBinding()
    }

    private func closeFromBinding() {
        guard shown else { return }
        closing = true
        popover.close()
        tearDownHosting()
        closing = false
        shown = false
    }

    private func tearDownHosting() {
        hosting?.graphHost?.endLifecycle()
        hosting = nil
        popover.contentView = nil
    }

    /// Waits for `source` to be in its window, as a toolbar item may not be in it yet, and then goes on.
    private func waitForWindow(of source: _PopoverHostView, then action: @escaping @MainActor () -> Void) {
        guard waitObserver == nil else { return }
        waitObserver = NotificationCenter.default.addObserver(
            forName: _PopoverApplication.didUpdateNotification, object: nil, queue: nil
        ) { [weak self, weak source] _ in
            MainActor.assumeIsolated {
                guard source?.window != nil else { return }
                self?.stopWaiting()
                action()
            }
        }
    }

    private func stopWaiting() {
        if let waitObserver { NotificationCenter.default.removeObserver(waitObserver) }
        waitObserver = nil
    }

    /// Gives the popover the size that what it shows takes on its own.
    private func fit(_ hosting: NSHostingView<AnyView>) {
        let ideal = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        let most = hosting.calculateFittingSize(proposal: .infinity)
        func length(_ ideal: Double, _ most: Double) -> Double {
            ideal == 0 && !most.isFinite ? _SystemPopoverMetrics.openLength : ideal
        }
        var size = popover.contentSize
        size.width = length(ideal.width, most.width)
        size.height = length(ideal.height, most.height)
        if popover.contentSize != size { popover.contentSize = size }
    }

    func popoverDidClose(_ notification: Notification) {
        stopWaiting()
        shown = false
        if !closing { tearDownHosting() }
        guard !closing, let isPresented else { return }
        if isPresented.wrappedValue { isPresented.wrappedValue = false }
    }
}
