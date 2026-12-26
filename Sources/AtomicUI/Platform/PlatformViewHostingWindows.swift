#if os(Windows)
import Foundation
import AtomicGraph
import AtomicGraphics
import AtomicRender
import AtomicKit
@_spi(Host) import AtomicCore

/// What the renderers of a hosting view resolve images with, all of them the same way.
@MainActor enum WindowsHostingRenderers {
    static let imageResolver: WindowsRenderer.ImageResolver = {
        if case .bitmap(let bitmap) = $0 { (bitmap.native as? NSImage)?.drawing } else { nil }
    }
}

/// A handle of a view of the platform whose view of AtomicKit is at hand.
protocol _WindowsHostedHandle: PlatformViewHandle {
    /// The view the representable made, while it is in the view tree.
    var platformView: AtomicKit.NSView? { get }
}

/// Runs what a view of AtomicKit needs when it is let go, on the main thread.
private func onMain(_ action: @escaping @MainActor () -> Void) {
    nonisolated(unsafe) let action = action
    DispatchQueue.main.async { MainActor.assumeIsolated { action() } }
}

/// A view of AtomicKit made by a representable, for as long as the representable is in the view tree.
final class _HostedViewRepresentable<Representable: NSViewRepresentable>: PlatformViewHandle, _WindowsHostedHandle,
    @unchecked Sendable {
    /// What is shown, once it is made. `nil` when the representable makes something that is not a view of AtomicKit.
    private(set) var view: AtomicKit.NSView?

    private var representable: Representable
    private let coordinator: Representable.Coordinator
    private let made: Representable.NSViewType
    private var context: Representable.Context

    @MainActor init(_ representable: Representable, environment: EnvironmentValues) {
        self.representable = representable
        coordinator = representable.makeCoordinator()
        context = Representable.Context(coordinator: coordinator, environment: environment)
        made = representable.makeNSView(context: context)
        view = made as? AtomicKit.NSView
    }

    var platformView: AtomicKit.NSView? { view }

    override func update(_ value: Any, environment: EnvironmentValues) {
        // The representable is known at once; the view is brought up to date outside the evaluation of the shared
        // graph: an `updateNSView` that writes an attribute with readers, such as the `rootView` of another hosting
        // view hosted in turn, would cut the evaluation short.
        guard let given = value as? Representable else { return }
        representable = given
        context.environment = environment
        nonisolated(unsafe) let (representable, context, made) = (given, context, made)
        if Graph.isUpdating {
            RunLoop.main.perform {
                MainActor.assumeIsolated {
                    representable.updateNSView(made, context: context)
                }
            }
        } else {
            representable.updateNSView(made, context: context)
        }
    }

    override func size(for proposal: ProposedLayoutSize) -> LayoutSize {
        MainActor.assumeIsolated {
            if let fitted = representable.sizeThatFits(ProposedViewSize(width: proposal.width, height: proposal.height),
                                                       nsView: made, context: context) {
                return LayoutSize(width: fitted.width, height: fitted.height)
            }
            let fitting = view?.fittingSize ?? NSSize(width: 0, height: 0)
            return LayoutSize(width: proposal.width ?? fitting.width, height: proposal.height ?? fitting.height)
        }
    }

    deinit {
        nonisolated(unsafe) let (made, coordinator) = (made, coordinator)
        onMain { Representable.dismantleNSView(made, coordinator: coordinator) }
    }
}

/// A controller of AtomicKit made by a representable, for as long as the representable is in the view tree.
final class _HostedViewControllerRepresentable<Representable: NSViewControllerRepresentable>: PlatformViewHandle,
    _WindowsHostedHandle, @unchecked Sendable {
    private(set) var view: AtomicKit.NSView?

    private var representable: Representable
    private let coordinator: Representable.Coordinator
    private let made: Representable.NSViewControllerType
    private var context: Representable.Context

    @MainActor init(_ representable: Representable, environment: EnvironmentValues) {
        self.representable = representable
        coordinator = representable.makeCoordinator()
        context = Representable.Context(coordinator: coordinator, environment: environment)
        made = representable.makeNSViewController(context: context)
        view = (made as? AtomicKit.NSViewController)?.view
    }

    var platformView: AtomicKit.NSView? { view }

    override func update(_ value: Any, environment: EnvironmentValues) {
        // Outside the evaluation of the graph, as the hosted view does.
        guard let given = value as? Representable else { return }
        representable = given
        context.environment = environment
        nonisolated(unsafe) let (representable, context, made) = (given, context, made)
        if Graph.isUpdating {
            RunLoop.main.perform {
                MainActor.assumeIsolated {
                    representable.updateNSViewController(made, context: context)
                }
            }
        } else {
            representable.updateNSViewController(made, context: context)
        }
    }

    override func size(for proposal: ProposedLayoutSize) -> LayoutSize {
        MainActor.assumeIsolated {
            if let fitted = representable.sizeThatFits(ProposedViewSize(width: proposal.width, height: proposal.height),
                                                       nsViewController: made, context: context) {
                return LayoutSize(width: fitted.width, height: fitted.height)
            }
            let fitting = view?.fittingSize ?? NSSize(width: 0, height: 0)
            return LayoutSize(width: proposal.width ?? fitting.width, height: proposal.height ?? fitting.height)
        }
    }

    deinit {
        nonisolated(unsafe) let (made, coordinator) = (made, coordinator)
        onMain { Representable.dismantleNSViewController(made, coordinator: coordinator) }
    }
}

/// Keeps the views of AtomicKit that a hosting view hosts where the hierarchy draws them, and draws them in the target
/// of the window with the commands that their `draw` leaves in their context.
@MainActor final class _WindowsPlatformViewStack {
    private struct Placed {
        let placement: PlatformViewPlacement
        let view: AtomicKit.NSView
    }

    private var placed: [Placed] = []
    /// What is drawn in front of each view of the platform, in order.
    private(set) var fronts: [DisplayList] = []

    var isEmpty: Bool { placed.isEmpty }
    var count: Int { placed.count }
    func front(at index: Int) -> DisplayList { fronts[index] }

    /// Keeps the views of `items`, and returns what is drawn behind the first of them.
    func prepare(_ items: [DisplayListItem]) -> [DisplayListItem] {
        let list = DisplayList(items: items)
        let found = list.platformViews()
        guard !found.isEmpty else {
            placed = []
            fronts = []
            return items
        }
        let parts = list.parts(cutAt: found.map(\.index))
        var kept: [Placed] = [], keptFronts: [DisplayList] = []
        for (placement, front) in zip(found, parts.dropFirst()) {
            guard let handle = placement.handle as? _WindowsHostedHandle, let view = handle.platformView else { continue }
            kept.append(Placed(placement: placement, view: view))
            keptFronts.append(front)
        }
        placed = kept
        fronts = keptFronts
        return parts[0].items
    }

    /// The frame of a hosted view in the hosting view, when it is one of those kept.
    func frameOf(_ view: AtomicKit.NSView) -> NSRect? {
        placed.first { $0.view === view }.map { NSRect(x: $0.placement.frame.origin.x, y: $0.placement.frame.origin.y,
                                                       width: $0.placement.frame.width, height: $0.placement.frame.height) }
    }

    /// The hosted view that the point of the hosting view is on, the last one drawn first.
    func hostedView(at point: LayoutPoint) -> AtomicKit.NSView? {
        for placed in placed.reversed() {
            let frame = placed.placement.clip ?? placed.placement.frame
            guard point.x >= frame.origin.x, point.y >= frame.origin.y,
                  point.x <= frame.origin.x + frame.width, point.y <= frame.origin.y + frame.height else { continue }
            return placed.view
        }
        return nil
    }

    /// Draws the view at `index` in the target of the window: its `draw` leaves commands in the coordinates of its
    /// bounds, which are drawn at the place of its placement. A hosted view that draws by itself, such as another
    /// hosting view, is told of the window and set at its place, and draws itself there.
    func drawView(at index: Int, in backend: any AtomicGraphics.D2DRenderTargetBackend, window hostWindow: NSWindow?,
                  at origin: NSPoint) {
        let placed = placed[index]
        // The view lays itself out for the size it is drawn with, and draws in the coordinates of its bounds.
        let ideal = placed.placement.size
        let size = NSSize(width: ideal.width, height: ideal.height)
        let frame = placed.placement.frame
        let client = AtomicGraphics.CGRect(x: origin.x + frame.origin.x, y: origin.y + frame.origin.y,
                                           width: frame.width, height: frame.height)
        let clientFrame = NSRect(origin: NSPoint(x: client.origin.x, y: client.origin.y),
                                 size: NSSize(width: size.width, height: size.height))
        if placed.view.window !== hostWindow { placed.view.window = hostWindow }
        if placed.view.frame != clientFrame { placed.view.frame = clientFrame }
        placed.view.layout()

        let clip = placed.placement.clip.map { clip in
            AtomicGraphics.CGRect(x: origin.x + clip.origin.x, y: origin.y + clip.origin.y,
                                  width: clip.width, height: clip.height)
        } ?? client
        backend.pushClip(rect: clip)

        let context = AtomicGraphics.CGContext(bounds: AtomicGraphics.CGRect(
            origin: AtomicGraphics.CGPoint(x: 0, y: 0), size: AtomicGraphics.CGSize(width: size.width, height: size.height)))
        placed.view.drawingContext = context
        placed.view.draw(NSRect(origin: NSPoint(x: 0, y: 0), size: size))
        placed.view.drawingContext = nil
        backend.execute(commands: context.drawingCommands.map { Self.translated($0, by: client.origin) })
        backend.popClip()
    }

    private static func translated(_ command: AtomicGraphics.CGContext.DrawingCommand,
                                   by offset: AtomicGraphics.CGPoint) -> AtomicGraphics.CGContext.DrawingCommand {
        func movedPoint(_ point: AtomicGraphics.CGPoint) -> AtomicGraphics.CGPoint {
            AtomicGraphics.CGPoint(x: point.x + offset.x, y: point.y + offset.y)
        }
        func movedRect(_ rect: AtomicGraphics.CGRect) -> AtomicGraphics.CGRect {
            AtomicGraphics.CGRect(x: rect.origin.x + offset.x, y: rect.origin.y + offset.y,
                                  width: rect.size.width, height: rect.size.height)
        }
        func movedPolygon(_ polygon: [AtomicGraphics.CGPoint]) -> [AtomicGraphics.CGPoint] { polygon.map(movedPoint) }
        func movedPath(_ path: AtomicGraphics.CGPath) -> AtomicGraphics.CGPath {
            let moved = AtomicGraphics.CGPath()
            for element in path.elements {
                switch element {
                case .moveToPoint(let at): moved.move(to: movedPoint(at))
                case .addLineToPoint(let at): moved.addLine(to: movedPoint(at))
                case .addQuadCurveToPoint(let control, let at): moved.addQuadCurve(to: movedPoint(at), control: movedPoint(control))
                case .addCurveToPoint(let control1, let control2, let at):
                    moved.addCurve(to: movedPoint(at), control1: movedPoint(control1), control2: movedPoint(control2))
                case .closeSubpath: moved.closeSubpath()
                }
            }
            return moved
        }
        switch command {
        case .fillRect(let rect, let color, let alpha): return .fillRect(movedRect(rect), color, alpha)
        case .strokeRect(let rect, let color, let width, let alpha): return .strokeRect(movedRect(rect), color, width, alpha)
        case .fillRoundedRect(let rect, let rx, let ry, let color, let alpha): return .fillRoundedRect(movedRect(rect), rx, ry, color, alpha)
        case .fillEllipse(let rect, let color, let alpha): return .fillEllipse(movedRect(rect), color, alpha)
        case .strokeEllipse(let rect, let color, let width, let alpha): return .strokeEllipse(movedRect(rect), color, width, alpha)
        case .fillPath(let path, let color, let alpha): return .fillPath(movedPath(path), color, alpha)
        case .strokePath(let path, let color, let width, let alpha): return .strokePath(movedPath(path), color, width, alpha)
        case .drawText(let text, let rect, let font, let size, let color): return .drawText(text, movedRect(rect), font, size, color)
        case .pushClip(let rect): return .pushClip(movedRect(rect))
        case .pushClipPolygons(let polygons): return .pushClipPolygons(polygons.map(movedPolygon))
        case .popClip: return .popClip
        case .fillLinearGradient(let rect, let start, let end, let stops, let alpha):
            return .fillLinearGradient(movedRect(rect), start: movedPoint(start), end: movedPoint(end), stops: stops, alpha: alpha)
        case .fillRadialGradient(let rect, let center, let startRadius, let endRadius, let stops, let alpha):
            return .fillRadialGradient(movedRect(rect), center: movedPoint(center), startRadius: startRadius, endRadius: endRadius,
                                       stops: stops, alpha: alpha)
        case .fillAngularGradient(let rect, let center, let startAngle, let endAngle, let stops, let alpha):
            return .fillAngularGradient(movedRect(rect), center: movedPoint(center), startAngle: startAngle, endAngle: endAngle,
                                        stops: stops, alpha: alpha)
        case .fillEllipticalGradient(let rect, let center, let startFraction, let endFraction, let stops, let alpha):
            return .fillEllipticalGradient(movedRect(rect), center: movedPoint(center), startFraction: startFraction,
                                           endFraction: endFraction, stops: stops, alpha: alpha)
        case .strokeLinearGradient(let polygons, let width, let start, let end, let stops, let alpha):
            return .strokeLinearGradient(polygons.map(movedPolygon), lineWidth: width, start: movedPoint(start), end: movedPoint(end),
                                         stops: stops, alpha: alpha)
        case .strokeAngularGradient(let polygons, let width, let center, let startAngle, let endAngle, let stops, let alpha):
            return .strokeAngularGradient(polygons.map(movedPolygon), lineWidth: width, center: movedPoint(center),
                                          startAngle: startAngle, endAngle: endAngle, stops: stops, alpha: alpha)
        case .strokeEllipticalGradient(let polygons, let width, let rect, let center, let startFraction, let endFraction,
                                       let stops, let alpha):
            return .strokeEllipticalGradient(polygons.map(movedPolygon), lineWidth: width, rect: movedRect(rect),
                                             center: movedPoint(center), startFraction: startFraction, endFraction: endFraction,
                                             stops: stops, alpha: alpha)
        case .strokeRadialGradient(let polygons, let width, let center, let startRadius, let endRadius, let stops, let alpha):
            return .strokeRadialGradient(polygons.map(movedPolygon), lineWidth: width, center: movedPoint(center),
                                         startRadius: startRadius, endRadius: endRadius, stops: stops, alpha: alpha)
        case .beginBlur(let radius): return .beginBlur(radius: radius)
        case .endBlur: return .endBlur
        case .beginBlendLayer(let mode): return .beginBlendLayer(mode)
        case .endBlendLayer: return .endBlendLayer
        }
    }
}
#endif
