// Where the items go and the button of the sidebar are the same on Windows; the controller below is the one of AppKit.
#if os(macOS)
import class AppKit.NSView
#endif
import Foundation
import struct AtomicGraphics.CGSize
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicGraph

/// Where the items of a toolbar go, as those of the system do.
struct _ToolbarArrangement: Equatable {
    /// The items in order, with the spaces, by their place in the entries.
    enum Item: Equatable {
        case entry(Int)
        case space, flexibleSpace
        /// What stays over the divider after a column of a split view.
        case separator(Int)
    }

    var items: [Item] = []
    /// The ones kept in the middle of the window.
    var centered: [Int] = []
    /// The ones that go before the title.
    var navigational: Set<Int> = []

    /// - Parameter pushesToTheEnd: Whether the items need a space before them to be at the end, as no title is there to
    ///   push them.
    /// - Parameter sidebar: Whether the sidebar of the split view under the toolbar shows, if there is one.
    init(_ entries: [_ToolbarEntry], pushesToTheEnd: Bool = false, sidebar: Bool? = nil) {
        guard let sidebar else {
            self.init(all: entries, Array(entries.indices), pushesToTheEnd: pushesToTheEnd)
            return
        }
        self.init()
        for (column, isLast) in [(0, false), (1, false), (nil, true)] as [(Int?, Bool)] {
            let own = entries.indices.filter { entries[$0].column == column }
            guard isLast || !own.isEmpty else { continue }
            let part = _ToolbarArrangement(all: entries, own, pushesToTheEnd: pushesToTheEnd && isLast)
            items += part.items
            centered += part.centered
            navigational.formUnion(part.navigational)
            // The items of a sidebar that is closed stay, before the title.
            if column == 0, !sidebar { navigational.formUnion(own) } else if let column { items.append(.separator(column)) }
        }
    }

    private init() {}

    private init(all entries: [_ToolbarEntry], _ indices: [Int], pushesToTheEnd: Bool) {
        var toggle: [Int] = []
        var secondary: [Int] = [], destructive: [Int] = [], middle: [Int] = [], cancellation: [Int] = [], others: [Int] = []
        var search: Int?
        for index in indices {
            let entry = entries[index]
            if entry.isSidebarToggle { toggle.append(index); continue }
            if entry.isSearch { search = index; continue }
            switch entry.placement.role {
            case .secondaryAction: secondary.append(index)
            case .destructiveAction: destructive.append(index)
            case .principal, .status: middle.append(index)
            case .cancellationAction: cancellation.append(index)
            case .navigation, .topBarLeading:
                navigational.insert(index)
                others.append(index)
            case .accessoryBar: continue
            default: others.append(index)
            }
        }
        centered = secondary + middle
        let first = secondary + destructive + middle, last = cancellation + others
        func placed(_ indices: [Int]) -> [Item] {
            indices.map { index in
                entries[index].spacer.map { $0 == .fixed ? .space : .flexibleSpace } ?? .entry(index)
            }
        }
        items = placed(toggle) + placed(first)
        if !last.isEmpty, !first.isEmpty || (pushesToTheEnd && !last.allSatisfy(navigational.contains)) {
            items.append(.flexibleSpace)
        }
        items += placed(last)
        if let search {
            if items.last != .flexibleSpace { items.append(.flexibleSpace) }
            items.append(.entry(search))
        }
    }
}

/// The button that shows and hides the sidebar of a split view.
struct _SidebarToggle: _RemoveGlobalActorIsolation, View {
    let split: _SplitToolbar

    var body: some View {
        Button(action: split.toggle) {
            Label(split.isSidebarShown ? "Hide Sidebar" : "Show Sidebar", systemImage: "sidebar.left")
        }
    }
}

#if os(macOS)
/// Shows the toolbar items of a window's root view in the window's native toolbar.
///
/// Each item is hosted by an `NSHostingView` of its own. While the arrangement stays the same, the items keep their
/// hosting views, and only the content that changed is replaced and measured again: the window's view asks for its
/// toolbar on every frame.
@MainActor final class _WindowToolbarController: NSObject, AtomicKit.NSToolbarDelegate {
    static let prefix = "atomic.toolbar."

    let toolbar: AtomicKit.NSToolbar
    /// The items the user can arrange have names; the others are known by their place.
    private let isCustomizable: Bool
    private var entries: [_ToolbarEntry] = []
    private var hosts: [NSHostingView<AnyView>] = []
    /// How the content of each host was laid out when the host took its size.
    private var fitted: [ObjectIdentifier: LayoutComputer] = [:]
    private var isCompactSearch = false
    private var arrangement: _ToolbarArrangement?
    private var ids: [String?] = []
    private var split: _SplitToolbar?
    private var mirror: _SplitMirror?
    private let accessoryBars = _AccessoryBars()
    private var accessoryHosts: [(id: String, host: NSHostingView<AnyView>)] = []


    /// - Parameter customizationID: Where what the user changes is kept, when the toolbar can be changed.
    init(customizationID: String? = nil) {
        isCustomizable = customizationID != nil
        toolbar = NSToolbar(identifier: customizationID ?? "atomic.toolbar.\(UUID().uuidString)")
        super.init()
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = isCustomizable
        toolbar.autosavesConfiguration = isCustomizable
    }

    var customizationID: String? { isCustomizable ? toolbar.identifier : nil }

    func update(
        _ all: [_ToolbarEntry],
        windowWidth: Double,
        hasFullSizeContentView: Bool,
        pushesToTheEnd: Bool = false,
        colorScheme: ColorScheme? = nil,
        accessoryBars: [String: ToolbarSettings.AccessoryBar] = [:],
        split: _SplitToolbar? = nil,
        hasSidebarToggle: Bool = false,
        in view: AppKit.NSView? = nil,
        attachTarget: AnyObject
    ) {
        updateAccessoryBars(all, accessoryBars, fallbackColorScheme: colorScheme, attachTarget: attachTarget)
        var entries = all.filter { if case .accessoryBar = $0.placement.role { false } else { true } }
        if let split {
            if hasSidebarToggle { entries.insert(sidebarToggle(split), at: 0) }
            if let view {
                if mirror == nil { mirror = _SplitMirror(in: view) }
                mirror?.follow(split)
            }
        }
        self.split = split
        self.entries = entries
        guard !entries.isEmpty else {
            removeToolbar(from: attachTarget)
            arrangement = nil
            hosts = []
            return
        }
        let isCompactSearch = hasFullSizeContentView
            ? windowWidth < 680
            : windowWidth < 460
        let newArrangement = _ToolbarArrangement(entries, pushesToTheEnd: pushesToTheEnd,
                                                 sidebar: mirror == nil ? nil : split?.isSidebarShown)
        let newIDs = entries.map(\.id)
        let appearance = colorScheme.flatMap { AppKit.NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) }
        guard newArrangement != arrangement || newIDs != ids || !hasToolbar(attachTarget) else {
            for (host, entry) in zip(hosts, entries) {
                let appearanceChanged = host.appearance?.name != appearance?.name
                if appearanceChanged { host.appearance = appearance }
                if isCompactSearch != self.isCompactSearch {
                    host.graphHost?.data.environment.value._toolbarCompactSearch = isCompactSearch
                } else if !appearanceChanged, haveSameContent(host.rootView, entry.view), host.isUpToDate,
                          let layout = host.layoutComputer, layout == fitted[ObjectIdentifier(host)] {
                    continue
                }
                host.rootView = entry.view
                fit(host)
            }
            self.isCompactSearch = isCompactSearch
            return
        }
        self.isCompactSearch = isCompactSearch
        fitted = [:]
        // The views of the items with a name are kept: the user may have put them anywhere.
        let known = Dictionary(zip(ids, hosts).compactMap { id, host in id.map { ($0, host) } }, uniquingKeysWith: { one, _ in one })
        arrangement = newArrangement
        ids = newIDs
        hosts = entries.map { entry in
            let host = isCustomizable ? entry.id.flatMap { known[$0] } ?? makeHost(entry.view, isInBar: true)
                : makeHost(entry.view, isInBar: true)
            host.appearance = appearance
            host.rootView = entry.view
            fit(host)
            return host
        }
        toolbar.centeredItemIdentifiers = Set(newArrangement.centered.map(identifier))
        let identifiers = defaultIdentifiers
        let isNew = !hasToolbar(attachTarget)
        if isNew { (attachTarget as? AtomicKit.NSWindow)?.toolbar = toolbar }
        if isCustomizable {
            // What the system put stays where it is, with the items that are new and without the ones that are gone.
            guard !isNew else { return }
            let here = toolbar.items.map(\.itemIdentifier)
            let all = Set(entries.indices.map(identifier))
            for (index, id) in here.enumerated().reversed() where id.rawValue.hasPrefix(Self.prefix) && !all.contains(id) {
                toolbar.removeItem(at: index)
            }
            for (index, id) in identifiers.enumerated() where id.rawValue.hasPrefix(Self.prefix) {
                guard !here.contains(id), known[String(id.rawValue.dropFirst(Self.prefix.count))] == nil else { continue }
                toolbar.insertItem(withItemIdentifier: id, at: index == identifiers.count - 1 ? toolbar.items.count : index)
            }
            return
        }
        // Attaching the toolbar fills it with the default items, so it is emptied afterwards.
        while !toolbar.items.isEmpty { toolbar.removeItem(at: 0) }
        for (index, id) in identifiers.enumerated() {
            toolbar.insertItem(withItemIdentifier: id, at: index)
        }
    }

    private func sidebarToggle(_ split: _SplitToolbar) -> _ToolbarEntry {
        var entry = _ToolbarEntry(id: "toggleSidebar", placement: .automatic, view: AnyView(_SidebarToggle(split: split)))
        entry.column = 0
        entry.isSidebarToggle = true
        return entry
    }

    func detach(from attachTarget: AnyObject) {
        mirror?.remove()
        mirror = nil
        removeToolbar(from: attachTarget)
        accessoryBars.update([], in: attachTarget)
        accessoryHosts = []
    }

    /// Whether the window shows this toolbar.
    private func hasToolbar(_ window: AnyObject) -> Bool { (window as? AtomicKit.NSWindow)?.toolbar === toolbar }

    /// Takes the toolbar away from the window, when it is the one it shows.
    private func removeToolbar(from window: AnyObject) {
        guard let window = window as? AtomicKit.NSWindow, window.toolbar === toolbar else { return }
        window.toolbar = nil
    }

    /// - Parameter isInBar: Whether it goes in the toolbar itself, where controls look their own way and are large.
    private func makeHost(_ view: AnyView, isInBar: Bool) -> NSHostingView<AnyView> {
        let host = NSHostingView(unsized: view)
        host.graphHost?.data.environment.value._toolbarCompactSearch = isCompactSearch
        if isInBar {
            host.graphHost?.data.environment.value._isInToolbar = true
            host.graphHost?.data.environment.value.controlSize = .large
            host.graphHost?.data.environment.value._defaultForegroundStyle = _ToolbarLook.plainStyle
        }
        return host
    }

    private static func separator(_ column: Int) -> AtomicKit.NSToolbarItem.Identifier {
        NSToolbarItem.Identifier("atomic.splitViewSeparator-\(column)")
    }

    private func identifier(_ index: Int) -> AtomicKit.NSToolbarItem.Identifier {
        NSToolbarItem.Identifier(Self.prefix + ((isCustomizable ? entries[index].id : nil) ?? String(index)))
    }

    private func identifiers(_ isIncluded: (_ToolbarEntry) -> Bool) -> [AtomicKit.NSToolbarItem.Identifier] {
        (arrangement?.items ?? []).compactMap { item in
            switch item {
            case .space: .space
            case .flexibleSpace: .flexibleSpace
            case let .separator(column): Self.separator(column)
            case let .entry(index): isIncluded(entries[index]) ? identifier(index) : nil
            }
        }
    }

    private var defaultIdentifiers: [AtomicKit.NSToolbarItem.Identifier] { identifiers(\.isShownByDefault) }

    /// Gives an item's view the size its content asks for.
    private func fit(_ host: NSHostingView<AnyView>) {
        let size = host.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        let roundedSize = AtomicGraphics.CGSize(width: ceil(size.width), height: ceil(size.height))
        host.frame.size = roundedSize.platformValue
        host.holdSize(roundedSize.platformValue)
        host.layout()
        host.needsLayout = false
        host.needsDisplay = true
        fitted[ObjectIdentifier(host)] = host.layoutComputer
    }

    /// Shows a bar under the toolbar for each name there are items for, with its items one after another.
    private func updateAccessoryBars(_ entries: [_ToolbarEntry], _ settings: [String: ToolbarSettings.AccessoryBar],
                                     fallbackColorScheme: ColorScheme? = nil, attachTarget: AnyObject) {
        var bars: [(id: String, views: [AnyView])] = []
        for entry in entries {
            guard case let .accessoryBar(id) = entry.placement.role, settings[id]?.isHidden != true else { continue }
            let view = AnyView(entry.view)
            if let index = bars.firstIndex(where: { $0.id == id }) { bars[index].views.append(view) } else { bars.append((id, [view])) }
        }
        guard !bars.isEmpty || !accessoryHosts.isEmpty else { return }
        let contents = bars.map { bar in
            AnyView(HStack(spacing: 8) {
                ForEach(bar.views.indices, id: \.self) { bar.views[$0] }
            }
            .controlSize(.small).buttonStyle(.accessoryBar)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .background(settings[bar.id].flatMap { $0.hidesBackground ? nil : $0.background } ?? AnyShapeStyle(.clear)))
        }
        let appearances = bars.map { bar -> AppKit.NSAppearance? in
            let scheme = settings[bar.id]?.colorScheme ?? fallbackColorScheme
            return scheme.flatMap { AppKit.NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) }
        }
        if accessoryHosts.map(\.id) == bars.map(\.id) {
            for ((bar, content), appearance) in zip(zip(accessoryHosts, contents), appearances) {
                bar.host.appearance = appearance
                if !haveSameContent(bar.host.rootView, content) {
                    bar.host.rootView = content
                }
            }
        } else {
            accessoryHosts = zip(zip(bars, contents), appearances).map { pair, appearance in
                let (bar, content) = pair
                let host = makeHost(content, isInBar: false)
                host.appearance = appearance
                host.sizingOptions = []
                host.frame.size = AtomicGraphics.CGSize(width: 100, height: 28).platformValue
                return (bar.id, host)
            }
        }
        accessoryBars.update(accessoryHosts.map(\.host), in: attachTarget)
    }

    func toolbar(
        _ toolbar: AtomicKit.NSToolbar,
        itemForItemIdentifier itemIdentifier: AtomicKit.NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> AtomicKit.NSToolbarItem? {
        for column in 0..<2 where itemIdentifier == Self.separator(column) {
            return mirror.map {
                NSTrackingSeparatorToolbarItem(identifier: itemIdentifier, splitView: $0.splitView, dividerIndex: column)
            }
        }
        guard let index = entries.indices.first(where: { identifier($0) == itemIdentifier }),
              hosts.indices.contains(index) else { return nil }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        let entry = entries[index]
        item.isNavigational = arrangement?.navigational.contains(index) == true
        if isCustomizable || entry.label != nil {
            let named = entry.label.map { makeHost($0, isInBar: true) } ?? hosts[index]
            if entry.label != nil { fit(named) }
            item.label = _accessibilityTitle(of: named) ?? entry.id ?? ""
        }
        if flag {
            item.view = hosts[index]
        } else {
            // The panel where the toolbar is changed shows a copy.
            let copy = makeHost(entry.view, isInBar: true)
            fit(copy)
            item.view = copy
        }
        return item
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: AtomicKit.NSToolbar) -> [AtomicKit.NSToolbarItem.Identifier] { defaultIdentifiers }

    func toolbarAllowedItemIdentifiers(_ toolbar: AtomicKit.NSToolbar) -> [AtomicKit.NSToolbarItem.Identifier] {
        identifiers { _ in true } + (isCustomizable ? [.space, .flexibleSpace] : [])
    }
}
#endif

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
    private var accessoryBars: [AtomicKit.NSTitlebarAccessoryViewController] = []
    /// A split view with the columns of the one that is drawn, unseen: the separators of the toolbar follow its
    /// dividers, as with the toolbar of AppKit on the Mac.
    private let mirror = AtomicKit.NSSplitView(frame: .zero)
    private var mirroredPositions: [Double] = []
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
        mirror.isVertical = true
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
        if let split { follow(split, in: window) }
        guard !entries.isEmpty else {
            if window.toolbar === toolbar { window.toolbar = nil }
            (self.entries, hosts, arrangement, ids) = ([], [], nil, [])
            return
        }
        let isCompactSearch = window.frame.size.width < 680
        let newArrangement = _ToolbarArrangement(entries, pushesToTheEnd: split != nil && (settings.hidesTitle || window.titleVisibility == .hidden), sidebar: split?.isSidebarShown)
        let newIDs = entries.map(\.id)
        let colorSchemeChanged = settings.colorScheme != appliedColorScheme
        appliedColorScheme = settings.colorScheme
        if newArrangement == arrangement, newIDs == ids, hosts.count == entries.count, window.toolbar === toolbar {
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
                fit(host)
            }
            self.isCompactSearch = isCompactSearch
            self.entries = entries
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
        if window.toolbar === toolbar {
            while !toolbar.items.isEmpty { toolbar.removeItem(at: 0) }
            for (index, id) in defaultIdentifiers.enumerated() { toolbar.insertItem(withItemIdentifier: id, at: index) }
        } else {
            // A toolbar that goes into a window takes the default items.
            window.toolbar = toolbar
        }
    }

    /// Puts the dividers of the mirror where those of the split view are.
    private func follow(_ split: _SplitToolbar, in window: AtomicKit.NSWindow) {
        let first = split.isSidebarShown ? split.sidebarWidth : 0
        let positions = [first] + (split.contentWidth.map { [first + $0] } ?? [])
        guard positions != mirroredPositions else { return }
        mirroredPositions = positions
        while mirror.subviews.count < positions.count + 1 { mirror.addSubview(AtomicKit.NSView(frame: .zero)) }
        while mirror.subviews.count > positions.count + 1 { mirror.subviews.last?.removeFromSuperview() }
        for (index, position) in positions.enumerated() { mirror.setPosition(position, ofDividerAt: index) }
        window.contentView?.needsDisplay = true
    }

    /// Gives the window the title and subtitle its views ask for, or the scene title while they give none.
    private func updateTitle(_ window: AtomicKit.NSWindow, from graph: GraphHost) {
        let title = graph.readRootPreference(NavigationTitleKey.self) ?? ""
        let subtitle = graph.readRootPreference(NavigationSubtitleKey.self) ?? ""
        if title != appliedTitle {
            if appliedTitle.isEmpty { titleOfScene = window.title }
            window.title = title.isEmpty ? titleOfScene : title
            appliedTitle = title
        }
        if subtitle != appliedSubtitle {
            window.subtitle = subtitle
            appliedSubtitle = subtitle
        }
    }

    private func updateAccessoryBars(_ all: [_ToolbarEntry], in window: AtomicKit.NSWindow) {
        let bars: [(id: String, view: AnyView)] = all.compactMap { entry in
            guard case let .accessoryBar(id) = entry.placement.role else { return nil }
            return (id, entry.view)
        }
        guard !bars.isEmpty else {
            if !accessoryHosts.isEmpty {
                accessoryHosts = []
                showAccessories([], in: window)
            }
            return
        }
        if accessoryHosts.map(\.id) == bars.map(\.id) {
            for (pair, bar) in zip(accessoryHosts, bars) where !haveSameContent(pair.host.rootView, bar.view) {
                pair.host.rootView = bar.view
                fit(pair.host)
            }
            return
        }
        accessoryHosts = bars.map { bar in
            let host = makeHost(bar.view)
            fit(host)
            return (bar.id, host)
        }
        showAccessories(accessoryHosts.map(\.host), in: window)
    }

    /// Shows a bar under the toolbar for each view, from top to bottom, as `_AccessoryBars` does on the Mac.
    private func showAccessories(_ views: [AtomicKit.NSView], in window: AtomicKit.NSWindow) {
        for bar in accessoryBars {
            if let index = window.titlebarAccessoryViewControllers.firstIndex(where: { $0 === bar }) {
                window.removeTitlebarAccessoryViewController(at: index)
            }
        }
        accessoryBars = views.map { view in
            let bar = AtomicKit.NSTitlebarAccessoryViewController()
            bar.layoutAttribute = .bottom
            bar.view = view
            window.addTitlebarAccessoryViewController(bar)
            return bar
        }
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
            return NSTrackingSeparatorToolbarItem(identifier: itemIdentifier, splitView: mirror, dividerIndex: column)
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
