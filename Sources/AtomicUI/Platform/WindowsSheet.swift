#if os(Windows)
import AtomicKit
@_spi(Host) import AtomicCore
import Foundation

// The sheets of a window as on the Mac: a window of their own, hanging from the window of the view. This is the same
// as `SystemSheet.swift`, with the windows of AtomicKit in place of those of AppKit; what is shown and how it is laid
// out is the same.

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
}

/// What a presentation shows, as on the Mac.
struct _PresentedPanel<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: () -> Content
    var body: some View { content() }
}

extension EnvironmentValues {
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

/// What a sheet shows, in the size and over the background it asks for.
private struct _SheetRoot: _RemoveGlobalActorIsolation, View {
    let content: AnyView
    let limit: LayoutSize
    let dismiss: () -> Void
    @State private var settings = PresentationSettings()

    /// Closes it as the user asks without its controls: after confirming it, or not at all.
    private func leave() {
        if let confirm = settings.confirm { confirm() } else if !settings.isDismissDisabled { dismiss() }
    }

    var body: some View {
        _SheetLayout(sizing: settings.sizing ?? AutomaticPresentationSizing(), limit: limit) {
            content
                .onPreferenceChange(PresentationSettingsKey.self) { settings = $0 }
                .modifier(_SheetToolbar(isSheet: true))
        }
        .background { settings.background }
        .background { Color.clear._barrier(cancel: leave) {} }
    }
}

/// Shows a sheet for as long as it is in the view tree: a window of its own over the one of the view.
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
}

private final class _SheetPresentation: @unchecked Sendable {
    var revision = 0
    /// The latest of the view.
    @MainActor var onDismiss: (() -> Void)?
    @MainActor var dismiss: (() -> Void)?
    @MainActor var isDark = false
    @MainActor private var content: AnyView?
    @MainActor private var hosting: NSHostingView<_SheetRoot>?
    @MainActor private var window: NSWindow?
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
                          dismiss: { [weak self] in MainActor.assumeIsolated { self?.dismiss?() } })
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
        hosting.onIdealSize = { [weak self] size in self?.resize(to: size) }
        let size = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .docModalWindow],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.contentView = hosting
        self.hosting = hosting
        self.window = window
        parent.beginSheet(window) { [self] _ in ended() }
        hosting.focusFirstField()
    }

    /// Follows the size of what it shows, in the middle of the window it is over.
    @MainActor private func fit() {
        guard let hosting else { return }
        resize(to: hosting.calculateFittingSize(proposal: .unspecified, isWhole: true))
    }

    @MainActor private func resize(to size: NSSize) {
        // It is called while the views are laid out.
        DispatchQueue.main.async { [weak self] in
            guard let self, !isClosed, let window else { return }
            let old = window.screenFrame
            guard old.size != size else { return }
            // The window it is over puts it in its middle.
            window.setFrame(NSRect(origin: old.origin, size: size), display: true)
        }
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
        DispatchQueue.main.async { parent.endSheet(window) }
    }

    @MainActor private func ended() {
        onDismiss?()
        window?.contentView = nil
        window?.close()
        hosting = nil
        window = nil
    }
}
#endif
