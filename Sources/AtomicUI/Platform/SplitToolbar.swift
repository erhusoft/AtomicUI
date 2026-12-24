import AtomicCore
#if os(macOS)
import AppKit
#endif

/// What the toolbar of a window has to know of the columns of the split view in it (`SwiftUI.NavigationSplitView`).
struct _SplitToolbar: Equatable {
    var isSidebarShown: Bool
    var sidebarWidth: Double
    /// The width of the middle column, when it shows.
    var contentWidth: Double?
    /// Shows or hides the sidebar.
    var toggle: () -> Void

    static func == (one: _SplitToolbar, other: _SplitToolbar) -> Bool {
        one.isSidebarShown == other.isSidebarShown && one.sidebarWidth == other.sidebarWidth
            && one.contentWidth == other.contentWidth
    }
}

/// The outermost split view is the one the toolbar follows.
struct _SplitToolbarKey: PreferenceKey {
    static var defaultValue: _SplitToolbar? { nil }

    static func reduce(value: inout _SplitToolbar?, nextValue: () -> _SplitToolbar?) {
        value = value ?? nextValue()
    }
}

nonisolated extension View {
    /// Says in which column of a split view the toolbar items of this view are, or that they are in the last one.
    func _toolbarColumn(_ column: Int?) -> some View {
        transformPreference(ToolbarItemsKey.self) { entries in
            for index in entries.indices { entries[index].column = column }
        }
    }
}

#if os(macOS)
/// A hidden split view with the columns of the one that is drawn: the toolbar of AppKit puts the button of the sidebar,
/// the title and the items where the dividers of a native split view are.
@MainActor final class _SplitMirror {
    private let controller = AppKit.NSSplitViewController()
    private var applied: _SplitToolbar?

    var splitView: AppKit.NSSplitView { controller.splitView }

    init(in view: AppKit.NSView) {
        func column() -> AppKit.NSViewController {
            let column = AppKit.NSViewController()
            column.view = AppKit.NSView(frame: .init(x: 0, y: 0, width: 10, height: 10))
            return column
        }
        let sidebar = AppKit.NSSplitViewItem(sidebarWithViewController: column())
        sidebar.minimumThickness = 1
        sidebar.maximumThickness = 10_000
        controller.addSplitViewItem(sidebar)
        for _ in 0..<2 {
            let item = AppKit.NSSplitViewItem(viewController: column())
            item.minimumThickness = 0
            controller.addSplitViewItem(item)
        }
        controller.splitView.dividerStyle = .thin
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.width, .height]
        controller.view.isHidden = true
        view.addSubview(controller.view)
    }

    /// Puts the dividers where those of the split view are.
    func follow(_ split: _SplitToolbar) {
        guard split != applied else { return }
        applied = split
        controller.view.layoutSubtreeIfNeeded()
        controller.splitViewItems[0].isCollapsed = !split.isSidebarShown
        let sidebar = split.isSidebarShown ? split.sidebarWidth + 1 : 0
        if split.isSidebarShown { controller.splitView.setPosition(split.sidebarWidth, ofDividerAt: 0) }
        controller.splitView.setPosition(sidebar + (split.contentWidth ?? 0), ofDividerAt: 1)
    }

    func remove() { controller.view.removeFromSuperview() }
}
#endif
