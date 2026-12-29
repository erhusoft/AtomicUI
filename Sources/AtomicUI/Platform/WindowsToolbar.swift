#if os(Windows)
import Foundation
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicGraph

/// Gives a window of Windows the title and the toolbar items its root view asks for, as `_WindowToolbarController` does
/// with the toolbar of AppKit on the Mac: the same arrangement, through the toolbar of AtomicKit, which places and draws
/// the items. Each item is hosted by an `NSHostingView` of its own, kept while the arrangement stays the same.
@MainActor final class _WindowsToolbarController: AtomicKit.NSToolbarDelegate {
    private let toolbar = AtomicKit.NSToolbar(identifier: "atomic.toolbar.\(UUID().uuidString)")
    private weak var window: AtomicKit.NSWindow?
    private var entries: [_ToolbarEntry] = []
    private var hosts: [NSHostingView<AnyView>] = []
    private var accessoryHosts: [(id: String, host: NSHostingView<AnyView>)] = []
    private var arrangement: _ToolbarArrangement?
    private var ids: [String?] = []
    private var isCompactSearch = false
    private var appliedTitle = "", titleOfScene = ""
    private var appliedSubtitle = ""
    private var appliedHidesTitle = false
    private var appliedColorScheme: ColorScheme?

    init() {
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
    }

    func update(_ window: AtomicKit.NSWindow, from graph: GraphHost) {
        self.window = window
        updateTitle(window, from: graph)
        let settings = graph.readRootPreference(ToolbarSettingsKey.self) ?? ToolbarSettings()
        if settings.hidesTitle != appliedHidesTitle {
            window.titleVisibility = settings.hidesTitle ? .hidden : .visible
            appliedHidesTitle = settings.hidesTitle
        }
        let allEntries = settings.isHidden ? [] : (graph.readRootPreference(ToolbarItemsKey.self) ?? [])
        updateAccessoryBars(allEntries, in: window)
        var entries = allEntries.filter {
            if case .accessoryBar = $0.placement.role { false } else { true }
        }
        let split = settings.isHidden ? nil : graph.readRootPreference(_SplitToolbarKey.self).flatMap { $0 }
        if let split, !settings.hidesSidebarToggle { entries.insert(sidebarToggle(split), at: 0) }
        // The separators of the toolbar follow the dividers of the split view.
        window.toolbarDividers = split.map { split in
            let first = split.isSidebarShown ? split.sidebarWidth : 0
            return [first] + (split.contentWidth.map { [first + $0] } ?? [])
        } ?? []
        guard !entries.isEmpty else {
            if toolbar.isAttached(to: window) { toolbar.detach(from: window) }
            (self.entries, hosts, arrangement, ids) = ([], [], nil, [])
            return
        }
        let isCompactSearch = window.frame.size.width < 680
        let newArrangement = _ToolbarArrangement(entries, pushesToTheEnd: split != nil && (settings.hidesTitle || window.titleVisibility == .hidden), sidebar: split?.isSidebarShown)
        let newIDs = entries.map(\.id)
        let colorSchemeChanged = settings.colorScheme != appliedColorScheme
        appliedColorScheme = settings.colorScheme
        if newArrangement == arrangement, newIDs == ids, hosts.count == entries.count, toolbar.isAttached(to: window) {
            var didChange = false
            for (host, entry) in zip(hosts, entries) {
                if colorSchemeChanged, let scheme = settings.colorScheme {
                    host.graphHost?.data.environment.value.colorScheme = scheme
                }
                if isCompactSearch != self.isCompactSearch {
                    host.graphHost?.data.environment.value._toolbarCompactSearch = isCompactSearch
                } else if !colorSchemeChanged, haveSameContent(host.rootView, entry.view) {
                    continue
                }
                host.rootView = entry.view
                didChange = fit(host) || didChange
            }
            self.isCompactSearch = isCompactSearch
            self.entries = entries
            if didChange { window.toolbarItemsDidChange() }
            return
        }
        self.isCompactSearch = isCompactSearch
        self.entries = entries
        arrangement = newArrangement
        ids = newIDs
        hosts = entries.map { entry in
            let host = makeHost(entry.view)
            if let scheme = settings.colorScheme {
                host.graphHost?.data.environment.value.colorScheme = scheme
            }
            fit(host)
            return host
        }
        toolbar.centeredItemIdentifiers = Set(newArrangement.centered.map(identifier))
        if toolbar.isAttached(to: window) {
            while !toolbar.items.isEmpty { toolbar.removeItem(at: 0) }
            for (index, id) in defaultIdentifiers.enumerated() { toolbar.insertItem(withItemIdentifier: id, at: index) }
        } else {
            // Attaching it fills it with the default items.
            toolbar.attach(to: window)
        }
        window.toolbarItemsDidChange()
    }

    /// Gives the window the title and subtitle its views ask for, or the scene title while they give none.
    private func updateTitle(_ window: AtomicKit.NSWindow, from graph: GraphHost) {
        let title = graph.readRootPreference(NavigationTitleKey.self) ?? ""
        let subtitle = graph.readRootPreference(NavigationSubtitleKey.self) ?? ""
        var changed = false
        if title != appliedTitle {
            if appliedTitle.isEmpty { titleOfScene = window.title }
            window.title = title.isEmpty ? titleOfScene : title
            appliedTitle = title
            changed = true
        }
        if subtitle != appliedSubtitle {
            window.subtitle = subtitle
            appliedSubtitle = subtitle
            changed = true
        }
        if changed { window.toolbarItemsDidChange() }
    }

    private func updateAccessoryBars(_ all: [_ToolbarEntry], in window: AtomicKit.NSWindow) {
        let bars: [(id: String, view: AnyView)] = all.compactMap { entry in
            guard case let .accessoryBar(id) = entry.placement.role else { return nil }
            return (id, entry.view)
        }
        guard !bars.isEmpty else {
            if !accessoryHosts.isEmpty {
                accessoryHosts = []
                window.toolbarAccessoryViews = []
            }
            return
        }
        if accessoryHosts.map(\.id) == bars.map(\.id) {
            var changed = false
            for (pair, bar) in zip(accessoryHosts, bars) {
                if !haveSameContent(pair.host.rootView, bar.view) {
                    pair.host.rootView = bar.view
                    changed = fit(pair.host) || changed
                }
            }
            if changed { window.toolbarItemsDidChange() }
            return
        }
        accessoryHosts = bars.map { bar in
            let host = makeHost(bar.view)
            fit(host)
            return (bar.id, host)
        }
        window.toolbarAccessoryViews = accessoryHosts.map(\.host)
    }

    private func sidebarToggle(_ split: _SplitToolbar) -> _ToolbarEntry {
        var entry = _ToolbarEntry(id: "toggleSidebar", placement: .automatic, view: AnyView(_SidebarToggle(split: split)))
        entry.column = 0
        entry.isSidebarToggle = true
        return entry
    }

    /// A view for an item, which looks as the items of a toolbar do.
    private func makeHost(_ view: AnyView) -> NSHostingView<AnyView> {
        let host = NSHostingView(unsized: view)
        host.graphHost?.data.environment.value._toolbarCompactSearch = isCompactSearch
        host.graphHost?.data.environment.value._isInToolbar = true
        host.graphHost?.data.environment.value.controlSize = .large
        host.graphHost?.data.environment.value._defaultForegroundStyle = _ToolbarLook.plainStyle
        return host
    }

    /// Gives an item's view the size its content asks for. Returns whether the size changed.
    @discardableResult
    private func fit(_ host: NSHostingView<AnyView>) -> Bool {
        let size = host.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        let rounded = NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        host.needsDisplay = true
        guard host.frame.size != rounded else { return false }
        host.frame.size = rounded
        return true
    }

    private static func separator(_ column: Int) -> AtomicKit.NSToolbarItem.Identifier {
        NSToolbarItem.Identifier("atomic.splitViewSeparator-\(column)")
    }

    private func identifier(_ index: Int) -> AtomicKit.NSToolbarItem.Identifier {
        NSToolbarItem.Identifier(_WindowsToolbarController.prefix + String(index))
    }

    private static let prefix = "atomic.toolbar."

    private var defaultIdentifiers: [AtomicKit.NSToolbarItem.Identifier] {
        (arrangement?.items ?? []).compactMap { item in
            switch item {
            case .space: .space
            case .flexibleSpace: .flexibleSpace
            case let .separator(column): Self.separator(column)
            case let .entry(index): entries[index].isShownByDefault ? identifier(index) : nil
            }
        }
    }

    func toolbar(
        _ toolbar: AtomicKit.NSToolbar,
        itemForItemIdentifier itemIdentifier: AtomicKit.NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> AtomicKit.NSToolbarItem? {
        for column in 0..<2 where itemIdentifier == Self.separator(column) {
            // On Windows the separator follows the divider the window is told of, not a view of the split.
            return window.map { NSTrackingSeparatorToolbarItem(identifier: itemIdentifier, splitView: $0, dividerIndex: column) }
        }
        guard let index = entries.indices.first(where: { identifier($0) == itemIdentifier }), hosts.indices.contains(index) else { return nil }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.isNavigational = arrangement?.navigational.contains(index) == true
        item.view = hosts[index]
        return item
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: AtomicKit.NSToolbar) -> [AtomicKit.NSToolbarItem.Identifier] { defaultIdentifiers }
}
#endif
