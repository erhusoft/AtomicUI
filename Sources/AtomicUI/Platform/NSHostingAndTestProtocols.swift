import Foundation
import AtomicCore

// MARK: - AccessibilityRotorContent Protocol

/// Protocol representing content within an accessibility rotor (`SwiftUI.AccessibilityRotorContent`).
public protocol _AccessibilityRotorContentProtocol {}

// MARK: - Testing Protocols

/// A view that defines animatable content for UI testing (`SwiftUI._AnimatableView`).
public protocol _AnimatableView: View {}

/// An internal interface for running performance tests (`SwiftUI._PerformanceTest`).
public protocol _PerformanceTest {
    var testName: String { get }
    func run()
}

/// An internal interface for running declarative view tests (`SwiftUI._ViewTest`).
public protocol _ViewTest {
    var testName: String { get }
    func run()
}

// MARK: - Enums

/// An internal identified tree of views (`SwiftUI._IdentifiedViewTree`).
public enum _IdentifiedViewTree: Sendable, Equatable, Hashable {
    case empty
    case tree(String)
}

/// Internal application wrapper enumeration (`SwiftUI.__App`).
public enum __App: Sendable, Equatable, Hashable {
    case `default`
    case custom(String)
}

// MARK: - NSHosting Family (Classes)

#if os(Windows)
import AtomicKit
#else
import AppKit
#endif
import AtomicGraph
@_spi(Host) import AtomicCore

/// An AppKit view that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingView`).
@MainActor
open class NSHostingView<Content: View>: _KeyboardInputView, @unchecked Sendable {
    public var rootView: Content {
        didSet {
            if graphHost != nil, let input = rootViewInput {
                input.value = rootView
            }
            rendererHost?.invalidateProperties(.rootView, mayDeferUpdate: false)
            #if canImport(Darwin)
            needsLayout = true
            #endif
        }
    }

    @_spi(Host) public private(set) var graphHost: GraphHost?
    private var rendererHost: HeadlessViewRenderer?
    private var rootViewInput: Attribute<Content>?
    @_spi(Host) public private(set) var currentLayoutOutput: WeakAttribute<LayoutComputer>?
    @_spi(Host) public private(set) var currentDisplayListOutput: WeakAttribute<DisplayList>?

    public init(rootView: Content) {
        self.rootView = rootView
        super.init(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        setupHost()
    }

    #if canImport(Darwin)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    #endif

    public override init(frame: NSRect) {
        fatalError("init(frame:) has not been implemented. Use init(rootView:)")
    }

    private func setupHost() {
        let host = GraphHost()
        self.graphHost = host
        self.rendererHost = HeadlessViewRenderer(host: host)
        #if canImport(Darwin)
        // Lay text out with the fonts it is drawn with.
        host.data.environment.value.textMeasurer = AppKitTextMeasurer()
        host.data.environment.value.imageProvider = AppKitImages()
        #endif

        host.onInstantiateOutputs = { [weak self] h in
            guard let self else { return }
            let outputs = h.makeRootView(self.rootView) { val, inputs in
                self.rootViewInput = val.value
                return Content._makeView(view: val, inputs: inputs)
            }
            if let layoutAttr = outputs[LayoutOutputKey.self] {
                self.currentLayoutOutput = WeakAttribute(layoutAttr)
            }
            if let displayListAttr = outputs[DisplayListOutputKey.self] {
                self.currentDisplayListOutput = WeakAttribute(displayListAttr)
            }
        }

        host.onUpdateCallback = { [weak self] in
            guard let self else { return }
            #if canImport(Darwin)
            self.needsLayout = true
            #else
            self.needsDisplay = true
            self.renderPass()
            #endif
        }

        // State may be written with no event behind it, as tasks do: draw it soon.
        host.onTransactionEnqueued = { [weak self] in
            self?.scheduleRedraw()
        }

        host.instantiateIfNeeded()
    }

    // MARK: - Animation

    /// The time animations are measured with, in seconds.
    var animationClock: () -> Double = { ProcessInfo.processInfo.systemUptime }

    /// What is drawn now: the display list, or a step on the way to it.
    private(set) var presentedItems: [DisplayListItem] = []

    private var animator = DisplayListAnimator()
    private var animationTimer: Foundation.Timer?

    /// Whether frames are being asked for.
    var isAnimationRunning: Bool {
        animationTimer != nil
    }

    /// Brings `presentedItems` up to date, and keeps a clock running while they move.
    private func advanceAnimations() {
        guard let host = graphHost,
              let weakDisplayList = currentDisplayListOutput,
              let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) else {
            return
        }
        presentedItems = animator.items(
            for: displayList.items, animation: host.takeChangeAnimation(), at: animationClock())

        if animator.isAnimating {
            guard animationTimer == nil else { return }
            let timer = Foundation.Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.advanceAnimations()
                    self.needsDisplay = true
                }
            }
            // Keep moving while menus are open or the window is being resized.
            RunLoop.main.add(timer, forMode: .common)
            animationTimer = timer
        } else {
            animationTimer?.invalidate()
            animationTimer = nil
        }
    }

    private var redrawScheduled = false

    nonisolated private func scheduleRedraw() {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.redrawScheduled else { return }
                self.redrawScheduled = false
                self.renderPass()
                self.needsDisplay = true
            }
        }
        MainActor.assumeIsolated { redrawScheduled = true }
    }

    #if canImport(Darwin)
    open override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            layout()
        }
    }

    open override func layout() {
        super.layout()
        renderPass()
    }

    open override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        // The content is laid out for the size of the view.
        needsLayout = true
        needsDisplay = true
    }

    open override var fittingSize: NSSize {
        calculateFittingSize(proposal: ProposedLayoutSize(width: frame.size.width, height: nil))
    }

    open override var isFlipped: Bool {
        true
    }

    open override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        window?.makeFirstResponder(self)
        handlePointerEvent(event)
    }

    open override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        handlePointerEvent(event)
    }

    open override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        handlePointerEvent(event)
    }

    override func deliver(_ input: TextInputEvent) {
        renderPass()
        if graphHost?.send(input) == true {
            renderPass()
            needsDisplay = true
        }
    }
    #else
    open override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            layout()
        }
    }

    open override func layout() {
        renderPass()
    }

    open var fittingSize: NSSize {
        calculateFittingSize(proposal: ProposedLayoutSize(width: frame.size.width, height: nil))
    }

    open override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        handlePointerEvent(event)
    }

    open override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        handlePointerEvent(event)
    }

    open override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        handlePointerEvent(event)
    }

    open override func keyDown(with event: NSEvent) {
        super.keyDown(with: event)
    }

    open override func keyUp(with event: NSEvent) {
        super.keyUp(with: event)
    }
    #endif

    /// Sends a pointer event to the views under it and draws what their actions changed.
    private func handlePointerEvent(_ event: NSEvent) {
        #if canImport(Darwin)
        let location = convert(event.locationInWindow, from: nil)
        #else
        let location = event.locationInWindow
        #endif
        let point = LayoutPoint(x: location.x, y: location.y)
        let pointerEvent: PointerEvent
        switch event.type {
        case .leftMouseDown:
            pointerEvent = .down(point, time: event.timestamp)
        case .mouseMoved, .leftMouseDragged:
            pointerEvent = .move(point, time: event.timestamp)
        case .leftMouseUp:
            pointerEvent = .up(point, time: event.timestamp)
        default:
            return
        }

        renderPass()
        if graphHost?.send(pointerEvent) == true {
            renderPass()
            needsDisplay = true
        }
    }

    /// Performs the synchronous graph rendering and layout update pass.
    private func renderPass() {
        graphHost?.setViewportSize(LayoutSize(width: frame.size.width, height: frame.size.height))
        guard let renderer = rendererHost else { return }
        renderer.render(at: Time(seconds: 0)) { h in
            h.instantiateIfNeeded()
        }
        // Lifecycle actions and focus requests change what is drawn, which may call for more of them. A view that
        // never settles is left for the next redraw.
        for _ in 0..<8 {
            guard let host = graphHost else { break }
            let ran = host.processLifecycle()
            let moved = host.reconcileFocus()
            guard ran || moved else { break }
            renderer.render(at: Time(seconds: 0)) { _ in }
        }
        advanceAnimations()
    }

    open override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        renderPass()
        #if canImport(Darwin)
        guard let nsContext = NSGraphicsContext.current else { return }
        let cgContext = nsContext.cgContext
        
        // Whether each open effect draws in a layer of its own.
        var layered: [Bool] = []
        // Images are not drawn with the alpha of the context, so it is kept here to hand it to them.
        var opacities: [Double] = [1]
        for item in presentedItems {
            let itemRect = CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
            if let content = item.content {
                switch content {
                case .fillRect(let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.fill(itemRect)
                case .strokeRect(let r, let g, let b, let a, let width):
                    cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.setLineWidth(width)
                    cgContext.stroke(itemRect)
                case .roundedRect(let cornerRadius, let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    let path = CGPath(roundedRect: itemRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
                    cgContext.addPath(path)
                    cgContext.fillPath()
                case .strokeRoundedRect(let cornerRadius, let r, let g, let b, let a, let width):
                    cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.setLineWidth(width)
                    let radius = max(0, min(cornerRadius, min(itemRect.size.width, itemRect.size.height) / 2))
                    cgContext.addPath(CGPath(roundedRect: itemRect, cornerWidth: radius, cornerHeight: radius, transform: nil))
                    cgContext.strokePath()
                case .strokeEllipse(let r, let g, let b, let a, let width):
                    cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.setLineWidth(width)
                    cgContext.strokeEllipse(in: itemRect)
                case .ellipse(let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.fillEllipse(in: itemRect)
                case .capsule(let r, let g, let b, let a):
                    let radius = min(itemRect.size.width, itemRect.size.height) / 2
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    let path = CGPath(roundedRect: itemRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
                    cgContext.addPath(path)
                    cgContext.fillPath()
                case .path(_, let r, let g, let b, let a, let isStroke, let lineWidth):
                    if isStroke {
                        cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                        cgContext.setLineWidth(lineWidth)
                        cgContext.stroke(itemRect)
                    } else {
                        cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                        cgContext.fill(itemRect)
                    }
                case .text(let string, let fontName, let fontSize, let isBold, let isItalic, let r, let g, let b, let a):
                    let font = platformFont(name: fontName, size: fontSize, isBold: isBold, isItalic: isItalic)
                    // If color is pure black on dark appearance, use labelColor
                    let isBlack = (r == 0.0 && g == 0.0 && b == 0.0)
                    let color = isBlack
                        ? NSColor.labelColor.withAlphaComponent(NSColor.labelColor.alphaComponent * a)
                        : NSColor(red: r, green: g, blue: b, alpha: a)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: font,
                        .foregroundColor: color
                    ]
                    if itemRect.size.height > fontSize * 1.5 {
                        // Several lines: let the text wrap at the width layout gave it, with room to spare below.
                        var area = itemRect
                        area.size.height *= 2
                        string.draw(in: area, withAttributes: attrs)
                    } else {
                        string.draw(at: NSPoint(x: itemRect.origin.x, y: itemRect.origin.y), withAttributes: attrs)
                    }
                case .image(let name, let bundle, _):
                    platformImage(named: name, bundle: bundle)?.draw(
                        in: itemRect, from: .zero, operation: .sourceOver, fraction: opacities.last ?? 1,
                        respectFlipped: true, hints: nil)
                case .symbol(let name, let pointSize, let r, let g, let b, let a):
                    // Black stands for the text color, as for text.
                    let color = r == 0 && g == 0 && b == 0
                        ? NSColor.labelColor.withAlphaComponent(NSColor.labelColor.alphaComponent * a)
                        : NSColor(red: r, green: g, blue: b, alpha: a)
                    platformSymbol(named: name, pointSize: pointSize, color: color)?.draw(
                        in: itemRect, from: .zero, operation: .sourceOver, fraction: opacities.last ?? 1,
                        respectFlipped: true, hints: nil)
                case .linearGradient:
                    break
                case .beginClip(let cornerRadius, let isEllipse):
                    opacities.append(opacities.last ?? 1)
                    layered.append(false)
                    cgContext.saveGState()
                    let radius = max(0, min(cornerRadius, min(itemRect.width, itemRect.height) / 2))
                    cgContext.addPath(isEllipse
                        ? CGPath(ellipseIn: itemRect, transform: nil)
                        : CGPath(roundedRect: itemRect, cornerWidth: radius, cornerHeight: radius, transform: nil))
                    cgContext.clip()
                case .beginShadow(let radius, let x, let y, let r, let g, let b, let a):
                    opacities.append(opacities.last ?? 1)
                    cgContext.saveGState()
                    // Shadows are not transformed with the drawing, so give them in the units of the context. Which way
                    // is down for them was measured: it points down only when a view in a window is captured into a
                    // bitmap, and up both on screen, which records a display list, and in a view with no window.
                    let ctm = cgContext.ctm
                    let capturingWindow = window != nil && cgContext.data != nil
                    cgContext.setShadow(
                        offset: CGSize(width: x * abs(ctm.a), height: (capturingWindow ? y : -y) * abs(ctm.d)),
                        blur: radius * 2 * abs(ctm.a),
                        color: CGColor(red: r, green: g, blue: b, alpha: a))
                    // The content casts one shadow as a whole, which clipping inside it does not cut off.
                    cgContext.beginTransparencyLayer(auxiliaryInfo: nil)
                    layered.append(true)
                case .beginOpacity(let opacity):
                    layered.append(false)
                    opacities.append(opacity)
                    cgContext.saveGState()
                    cgContext.setAlpha(opacity)
                case .beginScale(let scale):
                    opacities.append(opacities.last ?? 1)
                    layered.append(false)
                    cgContext.saveGState()
                    cgContext.translateBy(x: itemRect.midX, y: itemRect.midY)
                    // A scale of zero cannot be drawn into.
                    cgContext.scaleBy(x: max(scale, 0.001), y: max(scale, 0.001))
                    cgContext.translateBy(x: -itemRect.midX, y: -itemRect.midY)
                case .beginAnimation, .beginTransition:
                    opacities.append(opacities.last ?? 1)
                    layered.append(false)
                    cgContext.saveGState()
                case .endEffect:
                    if opacities.count > 1 { opacities.removeLast() }
                    if layered.popLast() == true {
                        cgContext.endTransparencyLayer()
                    }
                    cgContext.restoreGState()
                case .hitRegion, .lifecycle:
                    break
                case .layer(let opacity, _):
                    cgContext.setAlpha(opacity)
                }
            } else {
                cgContext.fill(itemRect)
            }
        }
        #else
        // Direct2D / DirectWrite drawing pipeline
        let targetBackend = window?.renderTarget
        let cgContext = CGContext(bounds: CGRect(x: dirtyRect.origin.x, y: dirtyRect.origin.y, width: dirtyRect.size.width, height: dirtyRect.size.height), renderTarget: targetBackend)
        
        guard let host = graphHost,
              let weakDisplayList = currentDisplayListOutput,
              let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) else {
            cgContext.flush()
            return
        }
        
        for item in displayList.items {
            let itemRect = CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
            if let content = item.content {
                switch content {
                case .fillRect(let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.fill(itemRect)
                case .strokeRect(let r, let g, let b, let a, let width):
                    cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.setLineWidth(width)
                    cgContext.stroke(itemRect)
                case .roundedRect(let cornerRadius, let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.fillRoundedRect(in: itemRect, cornerRadius: cornerRadius)
                case .strokeRoundedRect(let cornerRadius, let r, let g, let b, let a, let width):
                    cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.setLineWidth(width)
                    let radius = max(0, min(cornerRadius, min(itemRect.size.width, itemRect.size.height) / 2))
                    cgContext.addPath(CGPath(roundedRect: itemRect, cornerWidth: radius, cornerHeight: radius, transform: nil))
                    cgContext.strokePath()
                case .strokeEllipse(let r, let g, let b, let a, let width):
                    cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.setLineWidth(width)
                    cgContext.strokeEllipse(in: itemRect)
                case .ellipse(let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.fillEllipse(in: itemRect)
                case .capsule(let r, let g, let b, let a):
                    let radius = min(itemRect.size.width, itemRect.size.height) / 2
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    cgContext.fillRoundedRect(in: itemRect, cornerRadius: radius)
                case .path(_, let r, let g, let b, let a, let isStroke, let lineWidth):
                    if isStroke {
                        cgContext.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: a))
                        cgContext.setLineWidth(lineWidth)
                        cgContext.stroke(itemRect)
                    } else {
                        cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                        cgContext.fill(itemRect)
                    }
                case .text(let string, let fontName, let fontSize, _, _, let r, let g, let b, let a):
                    cgContext.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                    let line = CTLine(text: string, font: CTFont(name: fontName, size: fontSize))
                    line.draw(in: cgContext, at: CGPoint(x: itemRect.origin.x, y: itemRect.origin.y))
                case .image, .symbol:
                    cgContext.fill(itemRect)
                case .linearGradient:
                    cgContext.fill(itemRect)
                case .hitRegion, .lifecycle, .beginClip, .beginShadow, .beginOpacity, .beginAnimation, .beginTransition, .beginScale, .endEffect:
                    break
                case .layer(let opacity, _):
                    cgContext.setAlpha(opacity)
                }
            } else {
                cgContext.fill(itemRect)
            }
        }
        cgContext.flush()
        #endif
    }

    /// Measures the hosted hierarchy for a given proposed layout size.
    public func sizeThatFits(in proposal: ProposedViewSize) -> CGSize {
        let layoutProp = ProposedLayoutSize(width: proposal.width, height: proposal.height)
        let measured = calculateFittingSize(proposal: layoutProp)
        return CGSize(width: measured.width, height: measured.height)
    }

    private func calculateFittingSize(proposal: ProposedLayoutSize) -> NSSize {
        renderPass()
        guard let host = graphHost,
              let weakLayout = currentLayoutOutput,
              let computer: LayoutComputer = host.readWeakRootOutput(weakLayout) else {
            return NSSize(width: frame.size.width, height: frame.size.height)
        }
        let measured = computer.engine.size(proposal)
        return NSSize(width: measured.width, height: measured.height)
    }
}

/// An AppKit view controller that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingController`).
@MainActor
open class NSHostingController<Content: View>: @unchecked Sendable {
    public var rootView: Content
    public private(set) lazy var view: NSHostingView<Content> = NSHostingView(rootView: rootView)

    public init(rootView: Content) {
        self.rootView = rootView
    }
}

/// An AppKit menu item/menu that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingMenu`).
@MainActor
open class NSHostingMenu<Content: View>: @unchecked Sendable {
    public var rootView: Content

    public init(rootView: Content) {
        self.rootView = rootView
    }
}

/// Representation of an AppKit scene hosted in SwiftUI (`SwiftUI.NSHostingSceneRepresentation`).
@MainActor
open class NSHostingSceneRepresentation: @unchecked Sendable {
    public init() {}
}
