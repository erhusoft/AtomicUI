#if os(macOS)
import AppKit
import AtomicCore
import AtomicGraph

/// Shows the toolbar items of a window's root view in the window's native toolbar.
///
/// Each item is hosted by an `NSHostingView` of its own. Items placed as `.navigation` go first, then a flexible space,
/// then the others. While the placements stay the same, the items keep their hosting views and only their content is
/// replaced, so that the toolbar is not rebuilt on every frame.
@MainActor final class _WindowToolbarController: NSObject, NSToolbarDelegate {
    static let prefix = "atomic.toolbar."

    let toolbar = NSToolbar(identifier: "atomic.toolbar")
    private var hosts: [NSHostingView<AnyView>] = []
    private var identifiers: [NSToolbarItem.Identifier] = []
    private var placements: [ToolbarItemPlacement] = []

    /// The graph of the window's view, which the items share to read its state.
    private let graph: Graph

    init(graph: Graph) {
        self.graph = graph
        super.init()
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
    }

    func update(_ entries: [_ToolbarEntry], in window: NSWindow) {
        let newPlacements = entries.map(\.placement)
        guard newPlacements != placements || window.toolbar !== toolbar else {
            for (host, entry) in zip(hosts, entries) {
                host.rootView = entry.view
                fit(host)
            }
            return
        }
        placements = newPlacements
        hosts = entries.map { entry in
            let host = NSHostingView(rootView: entry.view, sharing: graph)
            fit(host)
            return host
        }
        let leading = entries.indices.filter { entries[$0].placement == .navigation }
        let trailing = entries.indices.filter { entries[$0].placement != .navigation }
        identifiers = leading.map(identifier) + [.flexibleSpace] + trailing.map(identifier)
        // Attaching the toolbar fills it with the default items, so it is emptied afterwards.
        if window.toolbar !== toolbar { window.toolbar = toolbar }
        while !toolbar.items.isEmpty { toolbar.removeItem(at: 0) }
        for (index, id) in identifiers.enumerated() {
            toolbar.insertItem(withItemIdentifier: id, at: index)
        }
    }

    private func identifier(_ index: Int) -> NSToolbarItem.Identifier {
        NSToolbarItem.Identifier(Self.prefix + String(index))
    }

    /// Gives an item's view the size its content asks for.
    private func fit(_ host: NSHostingView<AnyView>) {
        let size = host.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        host.frame.size = NSSize(width: ceil(size.width), height: ceil(size.height))
        host.layout()
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard itemIdentifier.rawValue.hasPrefix(Self.prefix),
              let index = Int(itemIdentifier.rawValue.dropFirst(Self.prefix.count)),
              hosts.indices.contains(index) else { return nil }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.view = hosts[index]
        return item
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { identifiers }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { identifiers }
}
#endif
