import Foundation
@_spi(Host) import AtomicCore
import AtomicKit
#if os(macOS)
import AppKit
#endif

private struct MenuBarExtraStyleKey: EnvironmentKey {
    static let defaultValue: any MenuBarExtraStyle = AutomaticMenuBarExtraStyle()
}

extension EnvironmentValues {
    /// How the items the app has in the menu bar open.
    var _menuBarExtraStyle: any MenuBarExtraStyle {
        get { self[MenuBarExtraStyleKey.self] }
        set { self[MenuBarExtraStyleKey.self] = newValue }
    }
}

extension Scene {
    /// Whether the items of the menu bar open a menu, as by default, or a window (`SwiftUI.Scene.menuBarExtraStyle(_:)`).
    public func menuBarExtraStyle<S: MenuBarExtraStyle>(_ style: S) -> some Scene {
        environment(\._menuBarExtraStyle, style)
    }
}

/// An item in the menu bar of the system, there while the app runs (`SwiftUI.MenuBarExtra`).
public struct MenuBarExtra<Label: View, Content: View>: Scene {
    let label: Label
    let content: Content
    let isInserted: Binding<Bool>?

    private init(_label: Label, isInserted: Binding<Bool>?, content: Content) {
        self.label = _label
        self.isInserted = isInserted
        self.content = content
    }

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(_label: label(), isInserted: nil, content: content())
    }

    /// An item that is in the menu bar while `isInserted` is true.
    public init(isInserted: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(_label: label(), isInserted: isInserted, content: content())
    }

    public var body: Never { fatalError("MenuBarExtra is a primitive scene") }
}

extension MenuBarExtra where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }

    public init(_ titleKey: LocalizedStringKey, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isInserted: isInserted, content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isInserted: isInserted, content: content) { Text(title) }
    }
}

extension MenuBarExtra where Label == AtomicUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { AtomicUI.Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { AtomicUI.Label(title, systemImage: systemImage) }
    }

    public init(_ titleKey: LocalizedStringKey, systemImage: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(title, systemImage: systemImage) }
    }

    public init(_ titleKey: LocalizedStringKey, image: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { AtomicUI.Label(title, image: image) }
    }

    public init(_ titleKey: LocalizedStringKey, image: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(title, image: image) }
    }
}

#if os(macOS)
/// Keeps an item in the menu bar and opens its menu, or its window under it.
@MainActor final class _MenuBarExtraController {
    static var activeControllers: [_MenuBarExtraController] = []

    /// The item, while it is in the menu bar.
    private(set) var statusItem: AtomicKit.NSStatusItem?
    let opensWindow: Bool
    let popover = AtomicKit.NSPopover()
    private var content: AnyView
    private var label: AnyView
    private var title: String?
    private var symbol: String?
    /// The buttons of the menu, kept so that they have their state.
    private let source = _MenuSource()
    private var menuContent: NSHostingView<AnyView>?
    /// The label, when the system does not draw it.
    private var labelView: NSHostingView<AnyView>?
    /// Follows whether the item is to be there.
    private var watcher: NSHostingView<AnyView>?

    init<Label: View, Content: View>(_ extra: MenuBarExtra<Label, Content>, environment: @escaping _SceneEnvironment = { _ in }) {
        var values = EnvironmentValues()
        environment(&values)
        opensWindow = values._menuBarExtraStyle is WindowMenuBarExtraStyle
        content = AnyView(_SceneContent(content: extra.content, environment: environment))
        label = AnyView(_SceneContent(content: extra.label, environment: environment))
        (title, symbol) = Self.parts(of: extra.label)
        guard let isInserted = extra.isInserted else {
            insert()
            return
        }
        if isInserted.wrappedValue { insert() }
        let watcher = NSHostingView(unsized: AnyView(
            _InsertionWatcher(isInserted: isInserted) { [weak self] inserted in
                inserted ? self?.insert() : self?.removeItem()
            }))
        _ = watcher.calculateFittingSize(proposal: ProposedLayoutSize(width: 1, height: 1))
        self.watcher = watcher
    }

    /// The title and the symbol of a label that is only that, which the system draws as in the rest of the menu bar.
    private static func parts(of label: Any) -> (title: String?, symbol: String?) {
        func symbol(_ image: Image) -> String? { if case let .system(name) = image.storage { name } else { nil } }
        switch label {
        case let text as Text: return (text.displayString, nil)
        case let image as Image: return (nil, symbol(image))
        case let label as AtomicUI.Label<Text, Image>: return (label.title.displayString, symbol(label.icon))
        default: return (nil, nil)
        }
    }

    private func insert() {
        guard statusItem == nil else { return }
        let item = AtomicKit.NSStatusBar.system.statusItem(withLength: AtomicKit.NSStatusItem.variableLength)
        statusItem = item
        if title != nil || symbol != nil {
            Self.show(title: title ?? "", symbol: symbol, in: item)
        } else if let button = item.button {
            // Any other label is drawn as it is, inside the button of the item.
            let hosting = NSHostingView(unsized: AnyView(label.allowsHitTesting(false)))
            labelView = hosting
            fit(hosting, in: item)
            if let view = hosting as Any as? AppKit.NSView { button.addSubview(view) }
        }
        item.onAction = { [weak self] in self?.open() }
    }

    /// Shows what the app says of the item now.
    func follow<Label: View, Content: View>(_ extra: MenuBarExtra<Label, Content>, environment: @escaping _SceneEnvironment) {
        content = AnyView(_SceneContent(content: extra.content, environment: environment))
        label = AnyView(_SceneContent(content: extra.label, environment: environment))
        menuContent?.rootView = AnyView(_MenuLines { content }._menuSource(source))
        let (title, symbol) = Self.parts(of: extra.label)
        if let statusItem {
            if title != nil || symbol != nil {
                if title != self.title || symbol != self.symbol {
                    Self.show(title: title ?? "", symbol: symbol, in: statusItem)
                }
            } else if let shown = labelView {
                shown.rootView = AnyView(label.allowsHitTesting(false))
                fit(shown, in: statusItem)
            }
        }
        (self.title, self.symbol) = (title, symbol)
    }

    /// Shows the symbol in the button of the item, as a template, or the title when there is no symbol.
    private static func show(title: String, symbol: String?, in item: AtomicKit.NSStatusItem) {
        guard let button = item.button else { return }
        if let symbol, let image = AppKit.NSImage(systemSymbolName: symbol, accessibilityDescription: title) {
            image.isTemplate = true
            button.image = image
            button.title = ""
        } else {
            button.image = nil
            button.title = title
        }
    }

    /// Gives the item of the menu bar the size of its label.
    private func fit(_ hosting: NSHostingView<AnyView>, in item: AtomicKit.NSStatusItem) {
        guard let button = item.button else { return }
        let size = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        item.length = ceil(size.width) + 8
        hosting.frame = .init(x: 4, y: (button.bounds.height - ceil(size.height)) / 2, width: ceil(size.width), height: ceil(size.height))
    }

    private func removeItem() {
        popover.close()
        if let statusItem { AtomicKit.NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
    }

    private func open() {
        if opensWindow { togglePopover() } else { openMenu() }
    }

    /// The items of the menu, as they are now.
    func entries() -> [_MenuEntry] {
        let hosting = menuContent ?? NSHostingView(unsized: AnyView(_MenuLines { content }._menuSource(source)))
        menuContent = hosting
        _ = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        return source.entries()
    }

    private func openMenu() {
        guard let button = statusItem?.button else { return }
        let menu = AppKit.NSMenu()
        menu.autoenablesItems = false
        menu.items = _nativeMenuItems(for: entries())
        menu.popUp(positioning: nil, at: AppKit.NSPoint(x: 0, y: button.bounds.height + 5), in: button)
    }

    private func togglePopover() {
        if popover.isShown { return popover.performClose(nil) }
        guard let button = statusItem?.button else { return }
        let hosting = NSHostingView(unsized: content)
        let fitting = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        hosting.frame.size.width = ceil(fitting.width)
        hosting.frame.size.height = ceil(fitting.height)
        popover.contentSize = AtomicKit.NSSize(width: ceil(fitting.width), height: ceil(fitting.height))
        popover.behavior = .transient
        popover.contentView = hosting
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: button.isFlipped ? .maxY : .minY)
    }

    func remove() {
        removeItem()
        Self.activeControllers.removeAll { $0 === self }
    }
}

/// Tells when a menu bar item is to be there or not. It reads the binding in its body, so that it follows its changes.
private struct _InsertionWatcher: _RemoveGlobalActorIsolation, View {
    let isInserted: Binding<Bool>
    let action: @MainActor (Bool) -> Void

    var body: some View {
        let action = action
        Color.clear.onChange(of: isInserted.wrappedValue) { _, inserted in
            MainActor.assumeIsolated { action(inserted) }
        }
    }
}
#endif

#if os(Windows)
@MainActor private final class _WindowsMenuBarExtraController {
    static var activeControllers: [_WindowsMenuBarExtraController] = []

    private var statusItem: AtomicKit.NSStatusItem?
    private var content: AnyView
    private var title: String
    private var isWindowStyle: Bool
    private var popupWindow: AtomicKit.NSWindow?

    init<Content: View, Label: View>(_ scene: MenuBarExtra<Content, Label>, environment: @escaping _SceneEnvironment) {
        self.title = Self.title(of: scene.label)
        var values = EnvironmentValues()
        environment(&values)
        self.isWindowStyle = values._menuBarExtraStyle is WindowMenuBarExtraStyle
        self.content = AnyView(_SceneContent(content: scene.content, environment: environment))
        if scene.isInserted?.wrappedValue ?? true { installItem() }
    }

    func follow<Content: View, Label: View>(_ scene: MenuBarExtra<Content, Label>, environment: @escaping _SceneEnvironment) {
        self.title = Self.title(of: scene.label)
        var values = EnvironmentValues()
        environment(&values)
        self.isWindowStyle = values._menuBarExtraStyle is WindowMenuBarExtraStyle
        self.content = AnyView(_SceneContent(content: scene.content, environment: environment))
        let inserted = scene.isInserted?.wrappedValue ?? true
        if inserted {
            if statusItem == nil { installItem() } else { statusItem?.title = title }
        } else {
            removeItem()
        }
    }

    private static func title<Label: View>(of label: Label) -> String {
        if let text = label as? Text { return text.plainString }
        if let pair = label as? AtomicUI.Label<Text, Image> { return pair.title.plainString }
        return "App"
    }

    private func installItem() {
        guard statusItem == nil else { return }
        let item = AtomicKit.NSStatusBar.system.statusItem(withLength: AtomicKit.NSStatusItem.variableLength)
        item.title = title
        item.onAction = { [weak self] in self?.open() }
        statusItem = item
    }

    private func removeItem() {
        popupWindow?.close()
        popupWindow = nil
        guard let item = statusItem else { return }
        AtomicKit.NSStatusBar.system.removeStatusItem(item)
        statusItem = nil
    }

    private func open() {
        guard let statusItem else { return }
        let anchor = statusItem.windowsAnchorPoint
        if isWindowStyle {
            if let popupWindow, popupWindow.isVisible {
                popupWindow.orderOut(nil)
                return
            }
            let hosting = NSHostingView(unsized: content)
            let size = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
            let w = max(120, size.width), h = max(60, size.height)
            let win = popupWindow ?? AtomicKit.NSWindow(
                contentRect: NSRect(x: anchor.x - w, y: max(0, anchor.y - h - 8), width: w, height: h),
                styleMask: [.titled, .docModalWindow],
                backing: .buffered,
                defer: false
            )
            win.isReleasedWhenClosed = false
            win.contentView = hosting
            win.setFrame(NSRect(x: max(0, anchor.x - w), y: max(0, anchor.y - h - 8), width: w, height: h), display: true)
            popupWindow = win
            win.makeKeyAndOrderFront(nil)
            return
        }
        let source = _MenuSource()
        let probe = NSHostingView(unsized: _MenuLines { content }._menuSource(source))
        _ = probe.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        let items = windowsMenuItems(for: source.entries())
        guard !items.isEmpty, let hostWindow = AtomicKit.NSApplication.shared.keyWindow ?? AtomicKit.NSApplication.shared.windows.first,
              let view = hostWindow.contentView else { return }
        let local = hostWindow.convertPoint(fromScreen: anchor)
        NSMenu(items: items).popUp(positioning: nil, at: view.convert(local, from: nil), in: view)
        _ = probe
    }
}
#endif

extension MenuBarExtra: _SceneInternal, _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .menuBarExtra, title: "", run: { entry in
            #if os(macOS)
            let controller = _MenuBarExtraController(self, environment: entry.changesToEnvironment)
            _MenuBarExtraController.activeControllers.append(controller)
            #elseif os(Windows)
            let controller = _WindowsMenuBarExtraController(self, environment: entry.changesToEnvironment)
            _WindowsMenuBarExtraController.activeControllers.append(controller)
            #endif
            return []
        }, follow: { entry, index in
            #if os(macOS)
            let controllers = _MenuBarExtraController.activeControllers
            if controllers.indices.contains(index) { controllers[index].follow(self, environment: entry.changesToEnvironment) }
            #elseif os(Windows)
            let controllers = _WindowsMenuBarExtraController.activeControllers
            if controllers.indices.contains(index) { controllers[index].follow(self, environment: entry.changesToEnvironment) }
            #endif
        })]
    }

    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        _entries().flatMap { $0.makeWindows() }
    }
}
