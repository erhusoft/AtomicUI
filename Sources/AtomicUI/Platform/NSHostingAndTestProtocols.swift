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
import WinAppKit
#else
import AppKit
#endif
import AtomicGraph
@_spi(Host) import AtomicCore

/// An AppKit view that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingView`).
@MainActor
open class NSHostingView<Content: View>: NSView, @unchecked Sendable {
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

        host.instantiateIfNeeded()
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

    /// Dispatches a pointer event to interactive controls and gestures in the hosted hierarchy.
    private func handlePointerEvent(_ event: NSEvent) {
        let point = LayoutPoint(x: event.locationInWindow.x, y: event.locationInWindow.y)
        let ptrEvent: PointerEvent
        switch event.type {
        case .leftMouseDown:
            ptrEvent = .down(point, time: event.timestamp)
        case .mouseMoved, .leftMouseDragged:
            ptrEvent = .move(point, time: event.timestamp)
        case .leftMouseUp:
            ptrEvent = .up(point, time: event.timestamp)
        default:
            return
        }

        // Trigger interactive controls and run render pass
        if case .up = ptrEvent {
            dispatchActionAt(point: point)
        }
    }

    /// Evaluates interactive targets at `point` and invokes their bound actions.
    private func dispatchActionAt(point: LayoutPoint) {
        // 1. Collect all actionable controls in the view hierarchy
        var allButtons: [any _ButtonActionTrigger] = []
        var allToggles: [any _ToggleActionTrigger] = []
        var queue: [Any] = [rootView]

        while !queue.isEmpty {
            let item = queue.removeFirst()
            if let button = item as? (any _ButtonActionTrigger) {
                allButtons.append(button)
            } else if let toggle = item as? (any _ToggleActionTrigger) {
                allToggles.append(toggle)
            }
            let mirror = Mirror(reflecting: item)
            for child in mirror.children {
                queue.append(child.value)
            }
        }

        // 2. Query DisplayList to perform spatial hit-testing against rendered items
        var matchedButton: (any _ButtonActionTrigger)?
        if let host = graphHost,
           let weakDisplayList = currentDisplayListOutput,
           let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) {
            for item in displayList.items.reversed() {
                let rect = CGRect(x: item.frame.x, y: item.frame.y, width: max(item.size.width, 100.0), height: max(item.size.height, 30.0))
                if rect.contains(CGPoint(x: point.x, y: point.y)) {
                    // Check if content matches text of a button
                    if case let .text(text, _, _, _, _, _, _, _, _) = item.content {
                        if let btn = allButtons.first(where: { $0._buttonLabelText == text }) {
                            matchedButton = btn
                            break
                        }
                    }
                }
            }
        }

        // 3. Fallback: if single button exists or direct match
        let targetButton = matchedButton ?? (allButtons.count == 1 ? allButtons.first : nil)
        var triggered = false

        if let targetButton {
            targetButton._triggerAction()
            triggered = true
        } else if let toggle = allToggles.first {
            toggle._triggerToggle()
            triggered = true
        } else if let fallback = allButtons.first {
            fallback._triggerAction()
            triggered = true
        }

        if triggered {
            renderPass()
            #if !canImport(Darwin)
            self.needsDisplay = true
            #endif
        }
    }

    /// Performs the synchronous graph rendering and layout update pass.
    private func renderPass() {
        graphHost?.setViewportSize(LayoutSize(width: frame.size.width, height: frame.size.height))
        guard let renderer = rendererHost else { return }
        renderer.render(at: Time(seconds: 0)) { h in
            h.instantiateIfNeeded()
        }
    }

    open override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        renderPass()
        #if canImport(Darwin)
        guard let nsContext = NSGraphicsContext.current else { return }
        let cgContext = nsContext.cgContext
        
        guard let host = graphHost,
              let weakDisplayList = currentDisplayListOutput,
              let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) else {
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
                    var font = NSFont(name: fontName, size: fontSize)
                        ?? NSFont.systemFont(ofSize: fontSize, weight: isBold ? .bold : .regular)
                    var traits: NSFontDescriptor.SymbolicTraits = font.fontDescriptor.symbolicTraits
                    if isBold { traits.insert(.bold) }
                    if isItalic { traits.insert(.italic) }
                    font = NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: fontSize) ?? font
                    // If color is pure black on dark appearance, use labelColor
                    let isBlack = (r == 0.0 && g == 0.0 && b == 0.0)
                    let color = isBlack ? NSColor.labelColor : NSColor(red: r, green: g, blue: b, alpha: a)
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
                case .image:
                    break
                case .linearGradient:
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
                case .image:
                    cgContext.fill(itemRect)
                case .linearGradient:
                    cgContext.fill(itemRect)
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
