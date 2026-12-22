#if os(macOS)
import Foundation
import struct AtomicGraphics.CGSize
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicGraph

/// Shows the toolbar items of a window's root view in the window's native toolbar.
///
/// Each item is hosted by an `NSHostingView` of its own. Items placed as `.navigation` go first, then a flexible space,
/// then the others. While the placements stay the same, the items keep their hosting views, and only the content that
/// changed is replaced and measured again: the window's view asks for its toolbar on every frame.
@MainActor final class _WindowToolbarController: NSToolbarDelegate {
    static let prefix = "atomic.toolbar."

    let toolbar = NSToolbar(identifier: "atomic.toolbar.\(UUID().uuidString)")
    private var hosts: [NSHostingView<AnyView>] = []
    /// How the content of each host was laid out when the host took its size.
    private var fitted: [ObjectIdentifier: LayoutComputer] = [:]
    private var isCompactSearch = false
    private var identifiers: [NSToolbarItem.Identifier] = []
    private var placements: [ToolbarItemPlacement] = []

    /// The graph of the window's view, which the items share to read its state.
    private let graph: Graph

    init(graph: Graph) {
        self.graph = graph
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
    }

    func update(
        _ entries: [_ToolbarEntry],
        windowWidth: Double,
        hasFullSizeContentView: Bool,
        attachTarget: AnyObject
    ) {
        let isCompactSearch = hasFullSizeContentView
            ? windowWidth < 680
            : windowWidth < 460
        let newPlacements = entries.map(\.placement)
        guard newPlacements != placements || !toolbar.isAttached(toNativeWindow: attachTarget) else {
            for (host, entry) in zip(hosts, entries) {
                if isCompactSearch != self.isCompactSearch {
                    host.graphHost?.data.environment.value._toolbarCompactSearch = isCompactSearch
                } else if haveSameContent(host.rootView, entry.view), host.isUpToDate,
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
        placements = newPlacements
        hosts = entries.map { entry in
            let host = NSHostingView(rootView: entry.view, sharing: graph)
            host.graphHost?.data.environment.value._toolbarCompactSearch = isCompactSearch
            host.graphHost?.data.environment.value._isInToolbar = true
            fit(host)
            return host
        }
        let leading = entries.indices.filter {
            switch entries[$0].placement.role {
            case .navigation, .cancellationAction, .topBarLeading: return true
            default: return false
            }
        }
        let center = entries.indices.filter {
            switch entries[$0].placement.role {
            case .principal, .status: return true
            default: return false
            }
        }
        let trailing = entries.indices.filter {
            switch entries[$0].placement.role {
            case .navigation, .cancellationAction, .topBarLeading, .principal, .status: return false
            default: return true
            }
        }
        if center.isEmpty {
            identifiers = leading.map(identifier) + [.flexibleSpace] + trailing.map(identifier)
        } else {
            identifiers = leading.map(identifier) + [.flexibleSpace] + center.map(identifier) + [.flexibleSpace] + trailing.map(identifier)
        }
        // Attaching the toolbar fills it with the default items, so it is emptied afterwards.
        if !toolbar.isAttached(toNativeWindow: attachTarget) {
            toolbar.attach(toNativeWindow: attachTarget)
        }
        while !toolbar.items.isEmpty { toolbar.removeItem(at: 0) }
        for (index, id) in identifiers.enumerated() {
            toolbar.insertItem(withItemIdentifier: id, at: index)
        }
    }

    func detach(from attachTarget: AnyObject) {
        toolbar.detach(fromNativeWindow: attachTarget)
    }

    private func identifier(_ index: Int) -> NSToolbarItem.Identifier {
        NSToolbarItem.Identifier(Self.prefix + String(index))
    }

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

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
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
