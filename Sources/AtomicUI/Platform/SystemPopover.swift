#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

private enum _SystemPopoverMetrics {
    /// What SwiftUI gives a popover where its content asks for nothing and takes all there is, as a list does.
    static let openLength = 250.0
}

@MainActor final class _SystemPopoverHost {
    weak var view: AppKit.NSView?

    init(view: AppKit.NSView) { self.view = view }
}

private struct _SystemPopoverHostKey: EnvironmentKey {
    static let defaultValue: _SystemPopoverHost? = nil
}

extension EnvironmentValues {
    var _systemPopoverHost: _SystemPopoverHost? {
        get { self[_SystemPopoverHostKey.self] }
        set { self[_SystemPopoverHostKey.self] = newValue }
    }
}

/// A popover on macOS: the system's transient `NSPopover`, attached to the presenting view with its arrow.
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
}

/// What is shown in another window than the view that presents it. The content is made here, so that the state it reads
/// is followed.
struct _PresentedPanel<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: () -> Content
    var body: some View { content() }
}

/// Where the popover goes: on the side of the view the arrow's edge names, above it when none is named (matching
/// SwiftUI on macOS).
private func _systemPopoverEdge(_ edge: Edge?) -> AppKit.NSRectEdge {
    switch edge {
    case .top: .maxY
    case .bottom: .minY
    case .leading: .maxX
    case .trailing: .minX
    case nil: .maxY
    }
}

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
            view.coordinator.update(owner)
        } else {
            // Toolbar hosts can be measured before AppKit installs the toolbar item in a window.
            view.onAttach = { [weak view] in view?.coordinator.update(owner) }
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

@MainActor final class _SystemPopoverCoordinator: NSObject, NSPopoverDelegate {
    let popover = AppKit.NSPopover()
    var hosting: NSHostingView<AnyView>?
    /// True while the coordinator closes the popover itself, so that the closing is not reported as the user's.
    var closing = false
    var shown = false
    private var clickMonitor: Any?

    override init() {
        super.init()
        popover.behavior = .transient
        popover.delegate = self
    }

    func update<Panel: View>(_ modifier: _SystemPopover<Panel>) {
        nonisolated(unsafe) let presented = modifier.isPresented
        if presented.wrappedValue {
            guard let anchor = anchorView, let presentingWindow = anchor.window else { return }
            let content = AnyView(_PresentedPanel(content: modifier.panel)
                .environment(\._isSceneRoot, false)
                .environment(\._usesWindowToolbar, false)
                .environment(\._isPresented, true)
                .environment(\.dismiss, DismissAction { presented.wrappedValue = false }))
            if shown, let hosting {
                hosting.appearance = AppKit.NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
                hosting.rootView = content
                fit(hosting)
            } else {
                // Start a new presentation with fresh view state, including its initial scroll position.
                let hosting = NSHostingView(unsized: content)
                hosting.controlActivationWindow = presentingWindow
                hosting.appearance = AppKit.NSAppearance(named: modifier.isDark ? .darkAqua : .aqua)
                self.hosting = hosting
                let controller = AppKit.NSViewController()
                controller.view = hosting
                popover.contentViewController = controller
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
            popover.show(relativeTo: modifier.positioningRect(in: anchor.bounds), of: anchor,
                         preferredEdge: _systemPopoverEdge(modifier.edge))
            shown = popover.isShown
            if shown { monitorOutsideClicks() }
        } else if shown, !closing {
            closeFromBinding()
        }
    }

    private weak var anchorView: _PopoverAnchorView?

    func attach(to anchor: _PopoverAnchorView) { anchorView = anchor }

    func detach() {
        closeFromBinding()
    }

    private func closeFromBinding() {
        stopMonitoringClicks()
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
        popover.contentViewController = nil
    }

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

    /// Gives the popover the size that what it shows takes on its own.
    private func fit(_ hosting: NSHostingView<AnyView>) {
        let ideal = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        let most = hosting.calculateFittingSize(proposal: .infinity)
        func length(_ ideal: Double, _ most: Double) -> Double {
            ideal == 0 && !most.isFinite ? _SystemPopoverMetrics.openLength : ideal
        }
        let size = AppKit.NSSize(width: length(ideal.width, most.width), height: length(ideal.height, most.height))
        // Once it is shown the popover places it, beside the room for the arrow and within the screen.
        if hosting.superview == nil { hosting.setFrameSize(size) }
        if popover.contentSize != size { popover.contentSize = size }
    }

    func popoverDidClose(_ notification: Notification) {
        stopMonitoringClicks()
        shown = false
        if !closing { tearDownHosting() }
        guard !closing, let isPresented = anchorView?.isPresented else { return }
        if isPresented.wrappedValue { isPresented.wrappedValue = false }
    }
}
#endif
