#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

/// An AppKit view made by a representable, for as long as the representable is in the view tree.
class _HostedPlatformView: PlatformViewHandle, @unchecked Sendable {
    /// What is shown, once it is made. `nil` when the representable makes something that is not an AppKit view.
    nonisolated(unsafe) fileprivate(set) var view: AppKit.NSView?

    /// Whether the appearance of the view is the one of its color scheme, and not its own.
    private nonisolated(unsafe) var hasAppearanceOfScheme = false

    /// Gives the view the color scheme of the views around it, when it is not that of the window. One it was given by
    /// the representable stays.
    @MainActor private func inheritAppearance(_ wanted: AppKit.NSAppearance.Name) {
        guard let view, hasAppearanceOfScheme || view.appearance == nil else { return }
        // Before it is in a window, there is no telling what is around it.
        let around = view.superview?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
        hasAppearanceOfScheme = around != wanted
        let name = hasAppearanceOfScheme ? wanted : nil
        if view.appearance?.name != name { view.appearance = name.flatMap(AppKit.NSAppearance.init(named:)) }
    }

    /// Gives a control the size and the state of the controls around it, which the representable may then change.
    @MainActor fileprivate func inherit(_ environment: EnvironmentValues) {
        inheritAppearance(environment.colorScheme == .dark ? .darkAqua : .aqua)
        guard let control = view as? AppKit.NSControl else { return }
        if control.isEnabled != environment.isEnabled { control.isEnabled = environment.isEnabled }
        let size = environment.controlSize.appKit
        if control.controlSize != size { control.controlSize = size }
    }

    /// The size the representable asks for, if it says one.
    @MainActor func customSize(_ proposal: ProposedLayoutSize) -> LayoutSize? { nil }

    override func size(for proposal: ProposedLayoutSize) -> LayoutSize {
        MainActor.assumeIsolated {
            if let size = customSize(proposal) { return size }
            guard let view else { return LayoutSize(width: proposal.width ?? 0, height: proposal.height ?? 0) }
            let intrinsic = view.intrinsicContentSize
            let fitting = view.constraints.isEmpty ? .zero : view.fittingSize
            return LayoutSize(
                width: Self.side(view, .horizontal, proposal.width, intrinsic: intrinsic.width, fitting: fitting.width),
                height: Self.side(view, .vertical, proposal.height, intrinsic: intrinsic.height, fitting: fitting.height))
        }
    }

    /// Only controls say where their text is.
    override func baselines(in size: LayoutSize) -> (first: Double, last: Double) {
        MainActor.assumeIsolated {
            guard let control = view as? AppKit.NSControl else { return (0, size.height) }
            let frame = control.frame(forAlignmentRect: AppKit.NSRect(origin: .zero, size: size))
            if control.frame.size != frame.size { control.setFrameSize(frame.size) }
            return (control.firstBaselineOffsetFromTop, size.height - control.lastBaselineOffsetFromBottom)
        }
    }

    /// The length along one side, as SwiftUI chooses it [O, measured with views of each kind and priority].
    @MainActor private static func side(
        _ view: AppKit.NSView, _ axis: AppKit.NSLayoutConstraint.Orientation, _ proposed: CGFloat?,
        intrinsic: CGFloat, fitting: CGFloat
    ) -> CGFloat {
        guard intrinsic != AppKit.NSView.noIntrinsicMetric else {
            // The view's own constraints decide. With none, it takes what it is offered.
            return fitting > 0 ? fitting : proposed ?? 0
        }
        guard let proposed else { return intrinsic }
        if proposed < intrinsic {
            return view.contentCompressionResistancePriority(for: axis).rawValue > 740 ? intrinsic : proposed
        }
        return view.contentHuggingPriority(for: axis).rawValue > 260 ? intrinsic : proposed
    }
}

extension AtomicCore.ControlSize {
    /// The size of AppKit's controls that stands for this one.
    var appKit: AppKit.NSControl.ControlSize {
        switch self {
        case .mini: .mini
        case .small: .small
        case .regular: .regular
        case .large, .extraLarge: .large
        }
    }
}

/// Runs what an AppKit view needs when it is let go, on the main thread.
private func onMain(_ action: @escaping @MainActor () -> Void) {
    nonisolated(unsafe) let action = action
    if Thread.isMainThread {
        MainActor.assumeIsolated { action() }
    } else {
        DispatchQueue.main.async { action() }
    }
}

final class _HostedViewRepresentable<Representable: NSViewRepresentable>: _HostedPlatformView, @unchecked Sendable {
    private var representable: Representable
    private let coordinator: Representable.Coordinator
    private let made: Representable.NSViewType
    private var context: Representable.Context

    @MainActor init(_ representable: Representable, environment: EnvironmentValues) {
        self.representable = representable
        coordinator = representable.makeCoordinator()
        context = Representable.Context(coordinator: coordinator, environment: environment)
        made = representable.makeNSView(context: context)
        super.init()
        view = made as? AppKit.NSView
    }

    override func update(_ value: Any, environment: EnvironmentValues) {
        // The hierarchy is brought up to date on the main thread.
        guard let given = value as? Representable else { return }
        nonisolated(unsafe) let (value, environment) = (given, environment)
        MainActor.assumeIsolated {
            representable = value
            context.environment = environment
            inherit(environment)
            value.updateNSView(made, context: context)
        }
    }

    override func customSize(_ proposal: ProposedLayoutSize) -> LayoutSize? {
        representable.sizeThatFits(ProposedViewSize(width: proposal.width, height: proposal.height), nsView: made, context: context)
            .map { LayoutSize(width: $0.width, height: $0.height) }
    }

    deinit {
        nonisolated(unsafe) let (made, coordinator) = (made, coordinator)
        onMain { Representable.dismantleNSView(made, coordinator: coordinator) }
    }
}

final class _HostedViewControllerRepresentable<Representable: NSViewControllerRepresentable>: _HostedPlatformView,
    @unchecked Sendable {
    private var representable: Representable
    private let coordinator: Representable.Coordinator
    private let made: Representable.NSViewControllerType
    private var context: Representable.Context

    @MainActor init(_ representable: Representable, environment: EnvironmentValues) {
        self.representable = representable
        coordinator = representable.makeCoordinator()
        context = Representable.Context(coordinator: coordinator, environment: environment)
        made = representable.makeNSViewController(context: context)
        super.init()
        view = (made as? AppKit.NSViewController)?.view
    }

    override func update(_ value: Any, environment: EnvironmentValues) {
        // The hierarchy is brought up to date on the main thread.
        guard let given = value as? Representable else { return }
        nonisolated(unsafe) let (value, environment) = (given, environment)
        MainActor.assumeIsolated {
            representable = value
            context.environment = environment
            inherit(environment)
            value.updateNSViewController(made, context: context)
        }
    }

    override func customSize(_ proposal: ProposedLayoutSize) -> LayoutSize? {
        representable.sizeThatFits(ProposedViewSize(width: proposal.width, height: proposal.height),
                                   nsViewController: made, context: context)
            .map { LayoutSize(width: $0.width, height: $0.height) }
    }

    deinit {
        nonisolated(unsafe) let (made, coordinator) = (made, coordinator)
        onMain { Representable.dismantleNSViewController(made, coordinator: coordinator) }
    }
}

private extension AppKit.NSRect {
    init(_ rect: LayoutRect) {
        self.init(x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height)
    }
}

extension AppKit.NSView {
    /// Says the size of the view to those that lay it out, such as a toolbar, which does not look at the frame again.
    func holdSize(_ size: AppKit.NSSize) {
        translatesAutoresizingMaskIntoConstraints = false
        for (attribute, length) in [(AppKit.NSLayoutConstraint.Attribute.width, size.width), (.height, size.height)] {
            if let held = constraints.first(where: { $0.identifier == "atomic.size" && $0.firstAttribute == attribute }) {
                if held.constant != length { held.constant = length }
            } else {
                let constraint = AppKit.NSLayoutConstraint(
                    item: self, attribute: attribute, relatedBy: .equal, toItem: nil, attribute: .notAnAttribute,
                    multiplier: 1, constant: length)
                constraint.identifier = "atomic.size"
                constraint.isActive = true
            }
        }
    }
}

/// Holds an AppKit view in a hosting view: it cuts it as the clips around it do, and gives it their opacity.
@MainActor private final class PlatformViewContainer: AppKit.NSView {
    private final class Holder: AppKit.NSView {
        override var isFlipped: Bool { true }
    }

    private let holder = Holder()

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        addSubview(holder)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Shows `view` where `placement` says, which is where its alignment rectangle goes: a control draws its shadow
    /// and its focus ring around it.
    func place(_ view: AppKit.NSView, _ placement: PlatformViewPlacement, scale: CGFloat) {
        var shown = AppKit.NSRect(placement.frame)
        if placement.frame.size == placement.size {
            // Views are on whole pixels, or what they draw would blur.
            shown.origin.x = (shown.origin.x * scale + 0.5).rounded(.down) / scale
            shown.origin.y = (shown.origin.y * scale + 0.5).rounded(.down) / scale
        }
        let area = placement.clip.map { AppKit.NSRect($0) } ?? shown
        if frame != area { frame = area }
        if clipsToBounds != (placement.clip != nil) { clipsToBounds = placement.clip != nil }
        if Double(layer?.cornerRadius ?? 0) != placement.cornerRadius { layer?.cornerRadius = placement.cornerRadius }
        if alphaValue != placement.opacity { alphaValue = placement.opacity }
        let hides = placement.opacity <= 0 || area.isEmpty
        if isHidden != hides { isHidden = hides }

        let size = AppKit.NSSize(width: placement.size.width, height: placement.size.height)
        let place = shown.offsetBy(dx: -area.minX, dy: -area.minY)
        if holder.frame != place || holder.bounds.size != size {
            holder.frame = place
            holder.bounds = AppKit.NSRect(origin: .zero, size: size)
        }
        if view.superview !== holder {
            view.translatesAutoresizingMaskIntoConstraints = true
            holder.addSubview(view)
        }
        let frame = view.frame(forAlignmentRect: holder.bounds)
        if view.frame != frame { view.frame = frame }
    }
}

/// Draws over the AppKit views what the hierarchy has in front of them. The pointer goes through it.
@MainActor private final class PlatformViewOverlay: AppKit.NSView {
    var list = DisplayList(items: [])
    let render: (DisplayList) -> Void

    init(render: @escaping (DisplayList) -> Void) {
        self.render = render
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: AppKit.NSPoint) -> AppKit.NSView? { nil }
    override func draw(_ dirtyRect: AppKit.NSRect) { render(list) }
}

/// Keeps the AppKit views of a hosting view where the hierarchy draws them.
@MainActor final class _PlatformViewStack {
    private var containers: [ObjectIdentifier: PlatformViewContainer] = [:]
    private var overlays: [PlatformViewOverlay] = []

    var isEmpty: Bool { containers.isEmpty }

    /// Shows the AppKit views of `items` in `host`, and returns what is drawn behind the first of them.
    func update(_ items: [DisplayListItem], in host: AppKit.NSView, render: @escaping (DisplayList) -> Void) -> [DisplayListItem] {
        let list = DisplayList(items: items)
        let placements = list.platformViews()
        if placements.isEmpty && containers.isEmpty { return items }
        let parts = placements.isEmpty ? [list] : list.parts(cutAt: placements.map(\.index))

        var kept: [ObjectIdentifier: PlatformViewContainer] = [:]
        var order: [AppKit.NSView] = []
        var used = 0
        for (placement, front) in zip(placements, parts.dropFirst()) {
            let key = ObjectIdentifier(placement.handle)
            if kept[key] == nil, let view = (placement.handle as? _HostedPlatformView)?.view {
                let container = containers[key] ?? PlatformViewContainer()
                container.place(view, placement, scale: host.window?.backingScaleFactor ?? 1)
                kept[key] = container
                order.append(container)
            }
            guard !front.items.isEmpty else { continue }
            if used == overlays.count { overlays.append(PlatformViewOverlay(render: render)) }
            let overlay = overlays[used]
            used += 1
            overlay.list = front
            if overlay.frame != host.bounds { overlay.frame = host.bounds }
            overlay.needsDisplay = true
            order.append(overlay)
        }
        for (key, container) in containers where kept[key] == nil { container.removeFromSuperview() }
        for overlay in overlays[used...] { overlay.removeFromSuperview() }
        overlays.removeSubrange(used...)
        containers = kept

        // Other subviews, such as the anchors of popovers, stay where they are.
        let current = host.subviews.filter { $0 is PlatformViewContainer || $0 is PlatformViewOverlay }
        if !current.elementsEqual(order, by: { $0 === $1 }) {
            for view in order { host.addSubview(view) }
        }
        return parts[0].items
    }

    /// What assistive technologies find inside the AppKit view of `handle`.
    func accessibilityChildren(of handle: PlatformViewHandle) -> [Any] {
        guard let container = containers[ObjectIdentifier(handle)], !container.isHidden else { return [] }
        return NSAccessibility.unignoredChildren(from: [container])
    }
}
#endif
