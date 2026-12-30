#if canImport(AppKit)
import AppKit
@_spi(Host) import AtomicCore
#elseif canImport(WinSDK)
import AtomicKit
@_spi(Host) import AtomicCore
import Foundation
#endif

// The sheets and alerts of a window: a window of their own over the one of the view, hanging from it as the Mac does.
// The same code shows them on every system; only how the window opens and goes away differs, in the bridges of
// AtomicKit and AppKit.

/// The view that presents sheets and popovers, as `SystemPopover.swift` keeps it on the Mac.
@MainActor final class _SystemPopoverHost {
    weak var view: NSView?

    init(view: NSView) { self.view = view }
}

private struct _SystemPopoverHostKey: EnvironmentKey {
    static let defaultValue: _SystemPopoverHost? = nil
}

extension EnvironmentValues {
    var _systemPopoverHost: _SystemPopoverHost? {
        get { self[_SystemPopoverHostKey.self] }
        set { self[_SystemPopoverHostKey.self] = newValue }
    }

    /// Everything there is in the environment: what is shown in another window takes it all.
    fileprivate var _all: EnvironmentValues { removingTracker() }

    /// The environment of the presenter with what belongs to the window that shows its content.
    fileprivate func _shown(in own: EnvironmentValues, dismiss: DismissAction) -> EnvironmentValues {
        var values = self
        values._systemPopoverHost = own._systemPopoverHost
        values._optionMenuPresenter = own._optionMenuPresenter
        values._actionMenuPresenter = own._actionMenuPresenter
        values._windowReference = own._windowReference
        values._scrollerGutter = own._scrollerGutter
        values.controlActiveState = own.controlActiveState
        values.displayScale = own.displayScale
        values._isSceneRoot = false
        values._usesWindowToolbar = false
        values._isInSheet = true
        values._isPresented = true
        values.dismiss = dismiss
        return values
    }
}

/// What a presentation shows: what is in the view tree as it is, to put it in the window of the sheet or popover.
struct _PresentedPanel<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: () -> Content
    var body: some View { content() }
}

/// What a sheet shows, in the size and over the background it asks for.
private struct _SheetRoot: _RemoveGlobalActorIsolation, View {
    let content: AnyView
    let limit: LayoutSize
    let isAlert: Bool
    let dismiss: () -> Void
    let preventTermination: (Bool) -> Void
    @State private var settings = PresentationSettings()

    /// Closes it as the user asks without its controls: after confirming it, or not at all.
    private func leave() {
        if let confirm = settings.confirm { confirm() } else if !settings.isDismissDisabled { dismiss() }
    }

    var body: some View {
        _SheetLayout(sizing: settings.sizing ?? AutomaticPresentationSizing(), limit: limit) {
            content
                .onPreferenceChange(PresentationSettingsKey.self) {
                    settings = $0
                    preventTermination($0.preventsTermination ?? true)
                }
                .modifier(_SheetToolbar(isSheet: !isAlert))
        }
        .background { settings.background }
        .background { Color.clear._barrier(cancel: isAlert ? nil : leave) {} }
    }
}

/// Shows a sheet of the system for as long as it is in the view tree: a window of its own over the one of the view, as
/// SwiftUI does on the Mac [O: mini apps «chain» and «hojas»].
struct _SystemSheet<Content: View>: _RemoveGlobalActorIsolation, View {
    let isPresented: Binding<Bool>
    var isAlert: Bool = false
    let onDismiss: (() -> Void)?
    let content: () -> Content

    @Environment(\._systemPopoverHost) private var host
    @Environment(\._all) private var environment
    @State private var sheet = _SheetPresentation()

    private struct Revision: Equatable { let number: Int }

    var body: some View {
        nonisolated(unsafe) let presented = isPresented
        let (host, sheet, onDismiss, environment, content) = (host, sheet, onDismiss, environment, content)
        // Goes up each time the view is evaluated, as what the sheet shows may be other.
        sheet.revision += 1
        let revision = Revision(number: sheet.revision)
        let dismiss = DismissAction { presented.wrappedValue = false }
        let shown = AnyView(_PresentedPanel(content: content).transformEnvironment(\.self) {
            $0 = environment._shown(in: $0, dismiss: dismiss)
        })
        return Color.clear
            .allowsHitTesting(false)
            ._onGeometry(for: Revision.self) { _ in revision } action: { _ in
                MainActor.assumeIsolated {
                    guard let view = host?.view else { return }
                    sheet.onDismiss = onDismiss
                    sheet.dismiss = { presented.wrappedValue = false }
                    sheet.isDark = environment.colorScheme == .dark
                    sheet.isAlert = isAlert
                    sheet.show(shown, over: view)
                }
            }
            .onDisappear { MainActor.assumeIsolated { sheet.close() } }
    }
}

/// Whether the sheets of a view are windows. They are drawn over the views where there is no window to put them on, as
/// in a picture.
@MainActor func _presentsWindows(_ host: _SystemPopoverHost?) -> Bool {
    guard let view = host?.view else { return false }
    return view.window?.isVisible == true || _isInApp
}

/// Whether this is an app of AtomicUI: its views are on the way to a window, if they are in none yet.
@MainActor var _isInApp = false

#if canImport(AppKit)
/// The sheet window: it passes Escape to its content, so that the barrier of the sheet can close it.
private final class _SheetWindow: AppKit.NSWindow {
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { true }

    @objc override func cancelOperation(_ sender: Any?) {
        if let onCancel { onCancel() } else { super.cancelOperation(sender) }
    }
}

private typealias _SheetWindowKind = _SheetWindow

/// Dimmed modal backdrop over the parent window while a centered alert is shown: blocks outside clicks and beeps.
private final class _AlertScrimWindow: AppKit.NSWindow {
    weak var alertWindow: AppKit.NSWindow?

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func mouseDown(with event: NSEvent) {
        AppKit.NSSound.beep()
        alertWindow?.makeKeyAndOrderFront(nil)
    }

    override func rightMouseDown(with event: NSEvent) {
        AppKit.NSSound.beep()
        alertWindow?.makeKeyAndOrderFront(nil)
    }

    override func otherMouseDown(with event: NSEvent) {
        AppKit.NSSound.beep()
        alertWindow?.makeKeyAndOrderFront(nil)
    }
}
#elseif canImport(WinSDK)
private typealias _SheetWindowKind = NSWindow
#endif

/// The sheets of a window, one at a time.
@MainActor private final class _SheetQueue {
    #if canImport(AppKit)
    private static let queues = NSMapTable<AppKit.NSWindow, _SheetQueue>.weakToStrongObjects()

    static func of(_ window: AppKit.NSWindow) -> _SheetQueue {
        if let queue = queues.object(forKey: window) { return queue }
        let queue = _SheetQueue()
        queues.setObject(queue, forKey: window)
        return queue
    }
    #elseif canImport(WinSDK)
    private static var queues: [ObjectIdentifier: _SheetQueue] = [:]

    static func of(_ window: NSWindow) -> _SheetQueue {
        if let queue = queues[ObjectIdentifier(window)] { return queue }
        let queue = _SheetQueue()
        queues[ObjectIdentifier(window)] = queue
        return queue
    }

    static func removeIfEmpty(_ window: NSWindow) {
        let key = ObjectIdentifier(window)
        guard let queue = queues[key], queue.current == nil, queue.waiting.isEmpty else { return }
        queues[key] = nil
    }
    #endif

    var current: _SheetPresentation?
    var waiting: [_SheetPresentation] = []
}

private final class _SheetPresentation: @unchecked Sendable {
    var revision = 0
    /// The latest of the view.
    @MainActor var onDismiss: (() -> Void)?
    @MainActor var dismiss: (() -> Void)?
    @MainActor var isDark = false
    @MainActor var isAlert = false
    @MainActor private var content: AnyView?
    @MainActor private var hosting: NSHostingView<_SheetRoot>?
    @MainActor private var window: _SheetWindowKind?
    #if canImport(AppKit)
    @MainActor private var scrim: _AlertScrimWindow?
    #endif
    @MainActor private var preventsTermination = true {
        didSet { window?.preventsApplicationTerminationWhenModal = preventsTermination }
    }
    @MainActor private weak var parent: NSWindow?
    @MainActor private var isClosed = false
    nonisolated(unsafe) private var observer: (any NSObjectProtocol)?

    nonisolated init() {}

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    @MainActor func show(_ content: AnyView, over view: NSView) {
        guard !isClosed else { return }
        self.content = content
        if let hosting {
            window?.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            hosting.rootView = root
            #if canImport(WinSDK)
            fit()
            #endif
            return
        }
        guard parent == nil else { return }
        guard let parent = view.window else {
            // The view is measured before its window is made.
            return wait { [weak view] in view?.window != nil } then: { [weak self, weak view] in
                if let self, let view, let content = self.content { show(content, over: view) }
            }
        }
        self.parent = parent
        let queue = _SheetQueue.of(parent)
        if queue.current == nil {
            queue.current = self
            openWhenVisible()
        } else {
            queue.waiting.append(self)
        }
    }

    @MainActor private var root: _SheetRoot {
        // Room for the edges of the window it is over.
        let around = parent?.contentLayoutRect.size ?? .zero
        return _SheetRoot(content: content ?? AnyView(EmptyView()), limit: LayoutSize(width: around.width, height: max(80, around.height - 12)),
                          isAlert: isAlert,
                          dismiss: { [weak self] in MainActor.assumeIsolated { self?.dismiss?() } },
                          preventTermination: { [weak self] prevents in MainActor.assumeIsolated { self?.preventsTermination = prevents } })
    }

    /// The window may have asked for the sheet before it is on the screen.
    @MainActor private func openWhenVisible() {
        guard let parent, !isClosed else { return }
        if parent.isVisible { return open(over: parent) }
        wait { [weak parent] in parent?.isVisible != false } then: { [weak self] in self?.openWhenVisible() }
    }

    /// Looks at `condition` each time the app goes over its windows.
    @MainActor private func wait(until condition: @escaping @MainActor () -> Bool, then action: @escaping @MainActor () -> Void) {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didUpdateNotification, object: nil, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard condition() else { return }
                self?.stopWaiting()
                action()
            }
        }
    }

    @MainActor private func stopWaiting() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }

    @MainActor private func open(over parent: NSWindow) {
        let hosting = NSHostingView(unsized: root)
        let size = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        #if canImport(AppKit)
        let styleMask: AppKit.NSWindow.StyleMask = isAlert ? [.titled, .fullSizeContentView] : [.titled, .docModalWindow]
        let window = _SheetWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: styleMask,
                                  backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.preventsApplicationTerminationWhenModal = preventsTermination
        window.appearance = AppKit.NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.contentView = hosting
        self.hosting = hosting
        self.window = window
        hosting.onIdealSize = { [weak self] in self?.resize(to: $0) }
        if isAlert {
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.standardWindowButton(.closeButton)?.isHidden = true
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            window.isMovable = false
            window.animationBehavior = .none
            let origin = NSPoint(
                x: (parent.frame.midX - size.width / 2).rounded(),
                y: (parent.frame.midY - size.height / 2).rounded()
            )
            window.setFrameOrigin(origin)

            let scrim = _AlertScrimWindow(contentRect: parent.frame, styleMask: [.borderless],
                                          backing: .buffered, defer: false)
            scrim.isReleasedWhenClosed = false
            scrim.isOpaque = false
            scrim.backgroundColor = .clear
            scrim.hasShadow = false
            scrim.ignoresMouseEvents = false
            scrim.alertWindow = window
            let backdrop = AppKit.NSView(frame: NSRect(origin: .zero, size: parent.frame.size))
            backdrop.wantsLayer = true
            backdrop.layer?.backgroundColor = AppKit.NSColor.black.withAlphaComponent(isDark ? 0.36 : 0.18).cgColor
            backdrop.layer?.cornerRadius = 10
            backdrop.layer?.masksToBounds = true
            scrim.contentView = backdrop
            self.scrim = scrim

            if _isInApp {
                window.alphaValue = 0
                scrim.alphaValue = 0
            }
            parent.addChildWindow(window, ordered: .above)
            window.addChildWindow(scrim, ordered: .below)
            window.makeKeyAndOrderFront(nil)
            if _isInApp {
                if let frameLayer = window.contentView?.superview?.layer ?? window.contentView?.layer {
                    let bounds = frameLayer.bounds
                    let anim = CABasicAnimation(keyPath: "transform")
                    anim.fromValue = Self.centeredScale(0.92, size: bounds.size)
                    anim.toValue = CATransform3DIdentity
                    anim.duration = 0.17
                    anim.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    frameLayer.add(anim, forKey: "alertAppearScale")
                }
                AppKit.NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.17
                    context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    window.animator().alphaValue = 1
                    scrim.animator().alphaValue = 1
                }
            }
        } else {
            window.onCancel = { [weak hosting] in
                guard let hosting else { return }
                _ = hosting.perform(_KeyShortcut("\u{1b}", modifiers: []))
            }
            parent.beginSheet(window) { [self] _ in ended() }
        }
        #elseif canImport(WinSDK)
        // A sheet hangs from its window without a title bar; an alert is centered over it and asks for nothing, so the
        // same window does for both: no chrome, and the parent takes no input while it is over.
        let window = _SheetWindowKind(contentRect: NSRect(origin: .zero, size: size),
                                      styleMask: [.titled, .docModalWindow], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.preventsApplicationTerminationWhenModal = preventsTermination
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.contentView = hosting
        self.hosting = hosting
        self.window = window
        hosting.onIdealSize = { [weak self] in self?.resize(to: $0) }
        if isAlert {
            window.titleVisibility = .hidden
            window.standardWindowButton(.closeButton)?.isHidden = true
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
        } else {
            window.alphaValue = 0
        }
        parent.beginSheet(window) { [self] _ in ended() }
        if _isInApp {
            if isAlert {
                window.animateIn(fadeFrom: 0, scaleFrom: 0.92, duration: 0.17)
            } else {
                window.animateIn(fadeFrom: 0, offsetY: 20, duration: 0.2)
            }
        }
        #endif
        hosting.renderPass()
        if window.firstResponder === window { window.makeFirstResponder(hosting) }
        hosting.focusFirstField()
        if !isAlert {
            DispatchQueue.main.async { [weak self, weak window, weak hosting] in
                guard let self, !self.isClosed, let window, let hosting else { return }
                hosting.renderPass()
                if window.firstResponder === window { window.makeFirstResponder(hosting) }
                hosting.focusFirstField()
                hosting.needsDisplay = true
            }
        }
    }

    /// Follows the size of what it shows, in the middle of the window it is over.
    @MainActor private func resize(to size: NSSize) {
        // It is called while the views are laid out.
        DispatchQueue.main.async { [weak self] in
            guard let self, !isClosed, let window else { return }
            #if canImport(AppKit)
            guard window.frame.size != size else { return }
            let old = window.frame
            window.setFrame(NSRect(x: (old.midX - size.width / 2).rounded(), y: (old.midY - size.height / 2).rounded(),
                                   width: size.width, height: size.height), display: true)
            #elseif canImport(WinSDK)
            let old = window.screenFrame
            guard old.size != size else { return }
            // The window it is over puts it in its middle.
            window.setFrame(NSRect(origin: old.origin, size: size), display: true)
            #endif
        }
    }

    /// Measures again what it shows, as its size may have changed without the layout having asked for it.
    @MainActor private func fit() {
        guard let hosting else { return }
        resize(to: hosting.calculateFittingSize(proposal: .unspecified, isWhole: true))
    }

    @MainActor func close() {
        guard !isClosed else { return }
        isClosed = true
        stopWaiting()
        guard let parent else { return }
        let queue = _SheetQueue.of(parent)
        queue.waiting.removeAll { $0 === self }
        guard queue.current === self else { return }
        queue.current = nil
        // The next one is made before this one goes.
        if !queue.waiting.isEmpty {
            let next = queue.waiting.removeFirst()
            queue.current = next
            next.openWhenVisible()
        } else {
            #if canImport(WinSDK)
            _SheetQueue.removeIfEmpty(parent)
            #endif
        }
        guard let window else { return }
        // The sheets over this one go with it.
        _SheetQueue.of(window).current?.close()
        // The views are being updated.
        #if canImport(AppKit)
        if isAlert {
            DispatchQueue.main.async { [self] in
                let finish: @MainActor () -> Void = { [self] in
                    if let scrim {
                        window.removeChildWindow(scrim)
                        scrim.orderOut(nil)
                        self.scrim = nil
                    }
                    parent.removeChildWindow(window)
                    ended()
                    parent.makeKeyAndOrderFront(nil)
                }
                if _isInApp {
                    scrim?.ignoresMouseEvents = true
                    if let frameLayer = window.contentView?.superview?.layer ?? window.contentView?.layer {
                        let bounds = frameLayer.bounds
                        let anim = CABasicAnimation(keyPath: "transform")
                        anim.fromValue = CATransform3DIdentity
                        anim.toValue = Self.centeredScale(0.94, size: bounds.size)
                        anim.duration = 0.15
                        anim.timingFunction = CAMediaTimingFunction(name: .easeIn)
                        anim.fillMode = .forwards
                        anim.isRemovedOnCompletion = false
                        frameLayer.add(anim, forKey: "alertDisappearScale")
                    }
                    AppKit.NSAnimationContext.runAnimationGroup({ context in
                        context.duration = 0.15
                        context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                        window.animator().alphaValue = 0
                        scrim?.animator().alphaValue = 0
                    }, completionHandler: {
                        MainActor.assumeIsolated { finish() }
                    })
                } else {
                    finish()
                }
            }
        } else {
            DispatchQueue.main.async { parent.endSheet(window) }
        }
        #elseif canImport(WinSDK)
        DispatchQueue.main.async { [self] in
            if _isInApp {
                // The alert scales down around its middle; the sheet only fades away.
                window.animateOut(scaleTo: isAlert ? 0.94 : 1, duration: 0.15) { parent.endSheet(window) }
            } else {
                parent.endSheet(window)
            }
        }
        #endif
    }

    #if canImport(AppKit)
    private static func centeredScale(_ s: CGFloat, size: CGSize) -> CATransform3D {
        var t = CATransform3DIdentity
        t = CATransform3DTranslate(t, size.width / 2, size.height / 2, 0)
        t = CATransform3DScale(t, s, s, 1)
        t = CATransform3DTranslate(t, -size.width / 2, -size.height / 2, 0)
        return t
    }
    #endif

    @MainActor private func ended() {
        window?.orderOut(nil)
        onDismiss?()
        window?.contentView = nil
        #if canImport(WinSDK)
        window?.close()
        #endif
        hosting = nil
        window = nil
    }
}
