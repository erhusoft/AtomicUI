#if canImport(AppKit)
import AppKit
import AtomicKit
typealias _SheetParentWindow = AppKit.NSWindow
typealias _SheetParentApplication = AppKit.NSApplication
typealias _SheetHostView = AppKit.NSView
typealias _SheetSize = AppKit.NSSize
#elseif canImport(WinSDK)
import AtomicKit
typealias _SheetParentWindow = NSWindow
typealias _SheetParentApplication = NSApplication
typealias _SheetHostView = NSView
typealias _SheetSize = NSSize
#endif
import Foundation
@_spi(Host) import AtomicCore

// The sheets and alerts of a window: a window of their own over the one of the view, hanging from it as the Mac does.
// There is one code for every system: the windows of AtomicKit present them, with the animation and the backdrop that
// each system has.

/// The view that presents sheets and popovers, as `SystemPopover.swift` keeps it on the Mac.
@MainActor final class _SystemPopoverHost {
    weak var view: _SheetHostView?

    init(view: _SheetHostView) { self.view = view }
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

/// The sheets of a window, one at a time.
@MainActor private final class _SheetQueue {
    private static var queues: [ObjectIdentifier: _SheetQueue] = [:]

    var current: _SheetPresentation?
    var waiting: [_SheetPresentation] = []

    static func of(_ window: _SheetParentWindow) -> _SheetQueue {
        if let queue = queues[ObjectIdentifier(window)] { return queue }
        let queue = _SheetQueue()
        queues[ObjectIdentifier(window)] = queue
        return queue
    }

    static func removeIfEmpty(_ window: _SheetParentWindow) {
        let key = ObjectIdentifier(window)
        guard let queue = queues[key], queue.current == nil, queue.waiting.isEmpty else { return }
        queues[key] = nil
    }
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
    @MainActor private var window: _SheetParentWindow?
    @MainActor private var preventsTermination = true {
        didSet { window?.preventsApplicationTerminationWhenModal = preventsTermination }
    }
    @MainActor private weak var parent: _SheetParentWindow?
    @MainActor private var isClosed = false
    nonisolated(unsafe) private var observer: (any NSObjectProtocol)?

    nonisolated init() {}

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    @MainActor func show(_ content: AnyView, over view: _SheetHostView) {
        guard !isClosed else { return }
        self.content = content
        if let hosting {
            window?.setWindowAppearance(isDark: isDark)
            hosting.rootView = root
            fit()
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
            forName: _SheetParentApplication.didUpdateNotification, object: nil, queue: nil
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

    @MainActor private func open(over parent: _SheetParentWindow) {
        let hosting = NSHostingView(unsized: root)
        let size = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        let window = _SheetParentWindow.modalSheetWindow(contentRect: NSRect(origin: .zero, size: size), isAlert: isAlert)
        window.preventsApplicationTerminationWhenModal = preventsTermination
        window.setWindowAppearance(isDark: isDark)
        window.contentView = hosting
        self.hosting = hosting
        self.window = window
        hosting.onIdealSize = { [weak self] in self?.resize(to: $0) }
        parent.presentSheet(window, isAlert: isAlert, animates: _isInApp,
                            onCancel: { [weak hosting] in
                                guard let hosting else { return }
                                _ = hosting.performShortcut(_KeyShortcut("\u{1b}", modifiers: []))
                            },
                            completionHandler: { [self] _ in ended() })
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
    @MainActor private func resize(to size: _SheetSize) {
        // It is called while the views are laid out.
        DispatchQueue.main.async { [weak self] in
            guard let self, !isClosed, let window else { return }
            window.resizeAttachedSheet(to: size)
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
            _SheetQueue.removeIfEmpty(parent)
        }
        guard let window else { return }
        // The sheets over this one go with it.
        _SheetQueue.of(window).current?.close()
        // The views are being updated.
        DispatchQueue.main.async { parent.dismissSheet(window) }
    }

    @MainActor private func ended() {
        window?.orderOut(nil)
        onDismiss?()
        window?.contentView = nil
        window?.close()
        hosting = nil
        window = nil
    }
}
