#if os(macOS)
import AppKit

/// What a screen reader calls the first thing a view shows.
@MainActor func _accessibilityTitle(of view: NSView) -> String? {
    var pending: [Any] = view.accessibilityChildren() ?? []
    while !pending.isEmpty {
        guard let element = pending.removeFirst() as? any NSAccessibilityProtocol else { continue }
        for name in [element.accessibilityLabel(), element.accessibilityTitle(), element.accessibilityValue() as? String] {
            if let name, !name.isEmpty { return name }
        }
        pending = (element.accessibilityChildren() ?? []) + pending
    }
    return nil
}

/// The bars under the toolbar of a window.
@MainActor final class _AccessoryBars {
    private var bars: [NSTitlebarAccessoryViewController] = []

    /// Shows a bar for each view, from top to bottom.
    func update(_ views: [NSView], in window: AnyObject) {
        guard bars.map(\.view) != views, let window = window as? NSWindow else { return }
        for bar in bars {
            if let index = window.titlebarAccessoryViewControllers.firstIndex(where: { $0 === bar }) {
                window.removeTitlebarAccessoryViewController(at: index)
            }
        }
        bars = views.map { view in
            let bar = NSTitlebarAccessoryViewController()
            bar.layoutAttribute = .bottom
            bar.view = view
            window.addTitlebarAccessoryViewController(bar)
            return bar
        }
    }
}
#endif
