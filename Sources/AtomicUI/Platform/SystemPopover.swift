#if canImport(AppKit)
import AppKit
@_spi(Host) import AtomicCore
#elseif canImport(WinSDK)
import AtomicKit
@_spi(Host) import AtomicCore
import Foundation
#endif

// A transient popover of the system, attached to the view that presents it with its arrow. The same code shows it on
// every system; only how it is anchored and shown differs, in the popovers of AtomicKit and AppKit.

private enum _SystemPopoverMetrics {
    /// What SwiftUI gives a popover where its content asks for nothing and takes all there is, as a list does.
    static let openLength = 250.0
}

/// A popover of the system: a transient `NSPopover`, attached to the presenting view with its arrow.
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

    #if canImport(AppKit)
    private static func flipped(_ rect: LayoutRect, in frame: AppKit.NSRect) -> AppKit.NSRect {
        AppKit.NSRect(x: frame.minX + rect.origin.x, y: frame.maxY - rect.origin.y - rect.height,
                      width: rect.width, height: rect.height)
    }

    /// The part of the presenting view the popover attaches to, in the view's own coordinates.
    fileprivate func positioningRect(in frame: AppKit.NSRect) -> AppKit.NSRect {
        switch anchor {
        case .rect(let source):
            // Layout coordinates count down from the top; the view's count up from the bottom.
            Self.flipped(source._part(of: LayoutRect(x: 0, y: 0, width: frame.width, height: frame.height)), in: frame)
        case .point(let point):
            AppKit.NSRect(x: frame.minX + point.x * frame.width, y: frame.maxY - point.y * frame.height, width: 0, height: 0)
        }
    }
    #elseif canImport(WinSDK)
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
    #endif
}

/// Where the popover goes: on the side of the view the arrow's edge names, above it when none is named (matching
/// SwiftUI on macOS). On Windows y goes down, so above the view is its lower edge there.
#if canImport(AppKit)
private func _systemPopoverEdge(_ edge: Edge?) -> AppKit.NSRectEdge {
    switch edge {
    case .top: .maxY
    case .bottom: .minY
    case .leading: .maxX
    case .trailing: .minX
    case nil: .maxY
    }
}
#elseif canImport(WinSDK)
private func _systemPopoverEdge(_ edge: Edge?) -> NSPopover.Edge {
    switch edge {
    case .top, nil: .minY
    case .bottom: .maxY
    case .leading: .maxX
    case .trailing: .minX
    }
}
#endif

#if canImport(AppKit)
/// Installs the anchor in the actual hosting view, including independent hosts in a toolbar.
private final class _SystemPopoverAttachment: @unchecked Sendable {
    var revision = 0
    @MainActor private var anchor: _PopoverAnchorView?

    @MainActor func update<Panel: View>(_ owner: _SystemPopover<Panel>, frame: LayoutRect, in source: AppKit.NSView) {
        guard owner.isPresented.wrappedValue || anchor != nil else { return }
        let view = anchor ?? _PopoverAnchorView()
        anchor = view
        let y = source.isFlipped ? frame.minY : source.bounds.maxY - frame.maxY
        view.frame = AppKit.NSRect(x: frame.minX, y: y, width: frame.width, height: frame.height)
        view.isPresented = owner.isPresented
        view.coordinator.attach(to: view)
        if view.superview !== source { source.addSubview(view) }
        if view.window != nil {
            view.coordinator.update(owner, frame: frame, in: source)
        } else {
            // Toolbar hosts can be measured before AppKit installs the toolbar item in a window.
            view.onAttach = { [weak view, weak source] in
                if let view, let source { view.coordinator.update(owner, frame: frame, in: source) }
            }
        }
    }

    @MainActor func remove() {
        anchor?.onAttach = nil
        anchor?.removeFromSuperview()
        anchor = nil
    }
}

@MainActor final class _PopoverAnchorView: AppKit.NSView {
    var isPresented: Binding<Bool>?
    var onAttach: (() -> Void)?
    let coordinator = _SystemPopoverCoordinator()

    override func hitTest(_ point: AppKit.NSPoint) -> AppKit.NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            coordinator.detach()
        } else {
            let action = onAttach
            onAttach = nil
            action?()
        }
    }
}
#elseif canImport(WinSDK)
/// What the view keeps of its popover: the coordinator that shows it, which the view finds again each time it is
/// measured.
internal final class _SystemPopoverAttachment: @unchecked Sendable {
    var revision = 0
    @MainActor lazy var coordinator = _SystemPopoverCoordinator()

    @MainActor func update<Panel: View>(_ owner: _SystemPopover<Panel>, frame: LayoutRect, in source: NSView) {
        coordinator.update(owner, frame: frame, in: source)
    }

    @MainActor func remove() {
        coordinator.detach()
    }
}
#endif

#if canImport(AppKit)
internal typealias _SystemPopoverCoordinatorBase = NSObject
#elseif canImport(WinSDK)
/// AtomicKit's `NSPopoverDelegate` only asks for `AnyObject`, as AppKit's does of an `NSObject`.
internal class _SystemPopoverCoordinatorBase {}
#endif

@MainActor final class _SystemPopoverCoordinator: _SystemPopoverCoordinatorBase, NSPopoverDelegate, @unchecked Sendable {
    let popover = NSPopover()
    var hosting: NSHostingView<AnyView>?
    /// True while the coordinator closes the popover itself, so that the closing is not reported as the user's.
    private var closing = false
    private var shown = false
    #if canImport(AppKit)
    private weak var anchorView: _PopoverAnchorView?
    private var clickMonitor: Any?
    #elseif canImport(WinSDK)
    private var isPresented: Binding<Bool>?
    nonisolated(unsafe) private var waitObserver: (any NSObjectProtocol)?

    deinit {
        if let waitObserver { NotificationCenter.default.removeObserver(waitObserver) }
    }
    #endif

    #if canImport(AppKit)
    override init() {
        super.init()
        popover.behavior = .transient
        popover.delegate = self
    }
    #elseif canImport(WinSDK)
    override init() {
        super.init()
        popover.behavior = .transient
        popover.delegate = self
    }
    #endif

    func update<Panel: View>(_ modifier: _SystemPopover<Panel>, frame: LayoutRect, in source: NSView) {
        nonisolated(unsafe) let presented = modifier.isPresented
        #if canImport(WinSDK)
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
        #endif
        if presented.wrappedValue {
            #if canImport(AppKit)
            guard let anchor = anchorView, let presentingWindow = anchor.window else { return }
            #endif
            let content = AnyView(_PresentedPanel(content: modifier.panel)
                .environment(\._isSceneRoot, false)
                .environment(\._usesWindowToolbar, false)
                .environment(\._isPresented, true)
                #if canImport(WinSDK)
                .environment(\.colorScheme, modifier.isDark ? .dark : .light)
                #endif
                .environment(\.dismiss, DismissAction { presented.wrappedValue = false }))
            #if canImport(WinSDK)
            popover.appearance = NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
            #endif
            if shown, let hosting {
                #if canImport(AppKit)
                hosting.appearance = AppKit.NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
                #endif
                hosting.rootView = content
                fit(hosting)
            } else {
                // Start a new presentation with fresh view state, including its initial scroll position.
                let hosting = NSHostingView(unsized: content)
                #if canImport(AppKit)
                hosting.controlActivationWindow = presentingWindow
                hosting.appearance = AppKit.NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
                self.hosting = hosting
                let controller = AppKit.NSViewController()
                controller.view = hosting
                popover.contentViewController = controller
                #elseif canImport(WinSDK)
                self.hosting = hosting
                popover.contentView = hosting
                #endif
                fit(hosting)
                hosting.onIdealSize = { [weak self, weak hosting] _ in
                    // It is called while the views are laid out.
                    DispatchQueue.main.async {
                        guard let self, self.shown, let hosting, hosting === self.hosting else { return }
                        self.fit(hosting)
                    }
                }
            }
            guard !shown else { return }
            #if canImport(AppKit)
            popover.show(relativeTo: modifier.positioningRect(in: anchor.bounds), of: anchor,
                         preferredEdge: _systemPopoverEdge(modifier.edge))
            shown = popover.isShown
            if shown { monitorOutsideClicks() }
            #elseif canImport(WinSDK)
            let wasShown = shown
            popover.show(relativeTo: modifier.positioningRect(in: frame), of: source, preferredEdge: _systemPopoverEdge(modifier.edge))
            shown = popover.isShown
            if shown, !wasShown {
                hosting?.renderPass()
                hosting?.focusFirstField()
            }
            #endif
        } else if shown, !closing {
            closeFromBinding()
        }
    }

    #if canImport(AppKit)
    func attach(to anchor: _PopoverAnchorView) { anchorView = anchor }

    /// Updates it from its anchor view alone: the anchor knows the presenting view and where it is.
    func update<Panel: View>(_ modifier: _SystemPopover<Panel>) {
        guard let anchor = anchorView else { return }
        update(modifier, frame: .zero, in: anchor)
    }
    #endif

    func detach() {
        #if canImport(WinSDK)
        stopWaiting()
        #endif
        closeFromBinding()
    }

    private func closeFromBinding() {
        #if canImport(AppKit)
        stopMonitoringClicks()
        #endif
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
        #if canImport(AppKit)
        popover.contentViewController = nil
        #elseif canImport(WinSDK)
        popover.contentView = nil
        #endif
    }

    #if canImport(AppKit)
    private func monitorOutsideClicks() {
        guard clickMonitor == nil else { return }
        clickMonitor = AppKit.NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            MainActor.assumeIsolated {
                self?.dismissIfOutside(event)
            }
            return event
        }
    }

    private func dismissIfOutside(_ event: AppKit.NSEvent) {
        guard popover.isShown, let panelWindow = hosting?.window, event.window !== panelWindow else { return }

        // Let the trigger process its click, so a button with a toggle binding can close the popover once.
        if let anchor = anchorView, let anchorWindow = anchor.window, event.window === anchorWindow,
           anchor.bounds.contains(anchor.convert(event.locationInWindow, from: nil)) {
            return
        }

        // Transient popovers can keep focus when a click is dispatched inside the presenting host.
        popover.performClose(nil)
    }

    private func stopMonitoringClicks() {
        guard let clickMonitor else { return }
        AppKit.NSEvent.removeMonitor(clickMonitor)
        self.clickMonitor = nil
    }
    #elseif canImport(WinSDK)
    /// Waits for `source` to be in its window, as a toolbar item may not be in it yet, and then goes on.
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
    #endif

    /// Gives the popover the size that what it shows takes on its own.
    private func fit(_ hosting: NSHostingView<AnyView>) {
        let ideal = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        let most = hosting.calculateFittingSize(proposal: .infinity)
        func length(_ ideal: Double, _ most: Double) -> Double {
            ideal == 0 && !most.isFinite ? _SystemPopoverMetrics.openLength : ideal
        }
        let size = NSSize(width: length(ideal.width, most.width), height: length(ideal.height, most.height))
        #if canImport(AppKit)
        // Once it is shown the popover places it, beside the room for the arrow and within the screen.
        if hosting.superview == nil { hosting.setFrameSize(size) }
        #endif
        if popover.contentSize != size { popover.contentSize = size }
    }

    func popoverDidClose(_ notification: Notification) {
        #if canImport(WinSDK)
        stopWaiting()
        #endif
        #if canImport(AppKit)
        stopMonitoringClicks()
        #endif
        shown = false
        if !closing { tearDownHosting() }
        #if canImport(AppKit)
        guard !closing, let isPresented = anchorView?.isPresented else { return }
        #elseif canImport(WinSDK)
        guard !closing, let isPresented else { return }
        #endif
        if isPresented.wrappedValue { isPresented.wrappedValue = false }
    }
}
