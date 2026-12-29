#if os(Windows)
import AtomicKit
@_spi(Host) import AtomicCore
import Foundation

// The popovers of a window as on the Mac: a window of their own with the bubble and its arrow, attached to the view.
// This is the same as `SystemPopover.swift`, with the popover of AtomicKit in place of the one of AppKit.

private enum _SystemPopoverMetrics {
    /// What SwiftUI gives a popover where its content asks for nothing and takes all there is, as a list does.
    static let openLength = 250.0
}

/// A popover on Windows: a transient `NSPopover` of AtomicKit, attached to the presenting view with its arrow.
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
                attachment.coordinator.update(owner, frame: placement.frame, in: source)
            }
        }
        .onDisappear {
            MainActor.assumeIsolated { attachment.coordinator.detach() }
        }
    }

    /// The part of the presenting view the popover attaches to, in the coordinates of the view that hosts it.
    fileprivate func positioningRect(in frame: LayoutRect) -> NSRect {
        switch anchor {
        case .rect(let source):
            let part = source._part(of: frame)
            return NSRect(x: part.origin.x, y: part.origin.y, width: part.width, height: part.height)
        case .point(let point):
            return NSRect(x: frame.origin.x + point.x * frame.width, y: frame.origin.y + point.y * frame.height, width: 0, height: 0)
        }
    }
}

/// Where the popover goes: on the side of the view the arrow's edge names, below it when none is named. The edges are
/// those of AtomicKit on Windows, where y goes down.
private func _systemPopoverEdge(_ edge: Edge?) -> AtomicKit.NSPopover.Edge {
    switch edge {
    case .top, nil: .maxY
    case .bottom: .minY
    case .leading: .maxX
    case .trailing: .minX
    }
}

/// What the view keeps of its popover.
private final class _SystemPopoverAttachment: @unchecked Sendable {
    var revision = 0
    @MainActor lazy var coordinator = _SystemPopoverCoordinator()
}

@MainActor private final class _SystemPopoverCoordinator: NSPopoverDelegate {
    let popover = AtomicKit.NSPopover()
    private var hosting: NSHostingView<AnyView>?
    /// True while the coordinator closes the popover itself, so that the closing is not reported as the user's.
    private var closing = false
    private var shown = false
    private var isPresented: Binding<Bool>?
    nonisolated(unsafe) private var waitObserver: (any NSObjectProtocol)?

    deinit {
        if let waitObserver { NotificationCenter.default.removeObserver(waitObserver) }
    }

    func update<Panel: View>(_ modifier: _SystemPopover<Panel>, frame: LayoutRect, in source: NSView) {
        nonisolated(unsafe) let presented = modifier.isPresented
        isPresented = presented
        popover.behavior = .transient
        popover.delegate = self
        guard presented.wrappedValue else {
            stopWaiting()
            if shown, !closing { closeFromBinding() }
            return
        }
        guard source.window != nil else {
            // The view may not be in its window yet (e.g. a toolbar item); retry when the app updates.
            waitForWindow(of: source) { [weak self, weak source] in
                guard let self, let source else { return }
                self.update(modifier, frame: frame, in: source)
            }
            return
        }
        stopWaiting()
        let content = AnyView(_PresentedPanel(content: modifier.panel)
            .environment(\._isSceneRoot, false)
            .environment(\._usesWindowToolbar, false)
            .environment(\._isPresented, true)
            .environment(\.colorScheme, modifier.isDark ? .dark : .light)
            .environment(\.dismiss, DismissAction { presented.wrappedValue = false }))
        popover.appearance = NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
        if shown, let hosting {
            hosting.rootView = content
            fit(hosting)
        } else {
            // Start a new presentation with fresh view state, including its initial scroll position.
            let hosting = NSHostingView(unsized: content)
            hosting.onIdealSize = { [weak self, weak hosting] _ in
                guard let self, let hosting, self.shown else { return }
                self.fit(hosting)
            }
            self.hosting = hosting
            popover.contentView = hosting
            fit(hosting)
        }
        // Once it is shown, this only follows the view it is attached to.
        let wasShown = shown
        popover.show(relativeTo: modifier.positioningRect(in: frame), of: source, preferredEdge: _systemPopoverEdge(modifier.edge))
        shown = popover.isShown
        if shown, !wasShown { hosting?.focusFirstField() }
    }

    private func waitForWindow(of source: NSView, then action: @escaping @MainActor () -> Void) {
        guard waitObserver == nil else { return }
        waitObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didUpdateNotification, object: nil, queue: nil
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

    /// Gives the popover the size that what it shows takes on its own.
    private func fit(_ hosting: NSHostingView<AnyView>) {
        let ideal = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        let most = hosting.calculateFittingSize(proposal: .infinity)
        func length(_ ideal: Double, _ most: Double) -> Double {
            ideal == 0 && !most.isFinite ? _SystemPopoverMetrics.openLength : ideal
        }
        let size = NSSize(width: length(ideal.width, most.width), height: length(ideal.height, most.height))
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
#endif
