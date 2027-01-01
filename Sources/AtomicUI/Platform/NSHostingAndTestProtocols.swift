import Foundation
import struct AtomicGraphics.CGRect
import AtomicCore

// MARK: - Testing Protocols

/// A view that defines animatable content for UI testing (`SwiftUI._AnimatableView`).
public protocol _AnimatableView: _RemoveGlobalActorIsolation, View {}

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
public enum _IdentifiedViewTree: Sendable, Equatable {
    case empty
    case proxy(_IdentifiedViewProxy)
    case array([_IdentifiedViewTree])

    /// Calls `body` with each of the identified views there are.
    public func forEach(_ body: (_IdentifiedViewProxy) -> Void) {
        switch self {
        case .empty: break
        case .proxy(let proxy): body(proxy)
        case .array(let trees): trees.forEach { $0.forEach(body) }
        }
    }
}

/// Internal application wrapper enumeration (`SwiftUI.__App`).
public enum __App: Sendable, Equatable, Hashable {
    case `default`
    case custom(String)
}

// MARK: - NSHosting Family (Classes)

#if os(macOS)
import enum AtomicGraphics.MacBitmapRenderer
import AppKit
import class AtomicKit.NSCursor
import class AtomicKit.NSTrackingArea
import class AtomicKit.NSAppearance
#elseif os(Windows)
import AtomicKit
#endif
import AtomicGraph
import AtomicRender
@_spi(Host) import AtomicCore

// Linux hosting and its AtomicRender executor are pending; do not alias another platform's host.
#if os(macOS)
/// Receives the choice made in a menu.
@MainActor private final class MenuChoice: NSObject {
    let choose: (Int) -> Void

    init(choose: @escaping (Int) -> Void) {
        self.choose = choose
    }

    @objc func pick(_ item: NSMenuItem) {
        Update.begin()
        choose(item.tag)
        Update.end()
    }
}
#endif

#if os(macOS)
/// Makes the layer AppKit makes for a view draw in the main thread, into a bitmap of 32 bits per pixel.
///
/// By itself it draws through the GPU once a view draws many things, which loads all the shaders of the system in the
/// memory of the app, some 60 MB. And it takes 64 bits per pixel when something in the view has more than 8 bits per
/// component. The class of the layer is private, so a subclass that does neither is made from it.
enum MainThreadLayer {
    @MainActor private static var classes: [ObjectIdentifier: AnyClass] = [:]
    /// Those of `classes`.
    @MainActor private static var made: Set<ObjectIdentifier> = []

    @MainActor static func convert(_ layer: CALayer) {
        guard let original = object_getClass(layer) else { return }
        // A layer that is put in again has its class already, maybe under one that observes it.
        var known: AnyClass? = original
        while let one = known {
            if made.contains(ObjectIdentifier(one)) { return }
            known = class_getSuperclass(one)
        }
        // What the layer has by now stays under what its class answers.
        layer.drawsAsynchronously = false
        layer.contentsFormat = .RGBA8Uint
        if let made = classes[ObjectIdentifier(original)] {
            object_setClass(layer, made)
            return
        }
        guard let new = objc_allocateClassPair(original, "AtomicMainThread_" + NSStringFromClass(original), 0) else {
            return
        }
        let isOn: @convention(block) (CALayer) -> Bool = { _ in false }
        let turnOn: @convention(block) (CALayer, Bool) -> Void = { _, _ in }
        let format: @convention(block) (CALayer) -> NSString = { _ in CALayerContentsFormat.RGBA8Uint.rawValue as NSString }
        let setFormat: @convention(block) (CALayer, NSString) -> Void = { _, _ in }
        for (selector, block) in [(#selector(getter: CALayer.drawsAsynchronously), isOn as Any),
                                  (#selector(setter: CALayer.drawsAsynchronously), turnOn as Any),
                                  (#selector(getter: CALayer.contentsFormat), format as Any),
                                  (#selector(setter: CALayer.contentsFormat), setFormat as Any)] {
            guard let method = class_getInstanceMethod(CALayer.self, selector) else { continue }
            class_addMethod(new, selector, imp_implementationWithBlock(block), method_getTypeEncoding(method))
        }
        // What a view draws outside of its bounds goes to a layer inside of this one, which would draw as it wants.
        let insert = #selector(CALayer.insertSublayer(_:at:))
        if let method = class_getInstanceMethod(original, insert) {
            typealias Insert = @convention(c) (CALayer, Selector, CALayer, UInt32) -> Void
            let insertSublayer = unsafeBitCast(method_getImplementation(method), to: Insert.self)
            let convertInserted: @convention(block) (CALayer, CALayer, UInt32) -> Void = { layer, inserted, index in
                insertSublayer(layer, insert, inserted, index)
                // Those of the views inside have one that answers for them.
                guard inserted.delegate == nil else { return }
                MainActor.assumeIsolated { convert(inserted) }
            }
            class_addMethod(new, insert, imp_implementationWithBlock(convertInserted), method_getTypeEncoding(method))
        }
        objc_registerClassPair(new)
        classes[ObjectIdentifier(original)] = new
        made.insert(ObjectIdentifier(new))
        object_setClass(layer, new)
    }
}
#endif


#if os(macOS)
/// Where the content of a window is drawn, behind the AppKit views in it.
///
/// The layer AppKit makes for a view records all that is drawn, to find out how far it goes, and draws it afterwards.
/// How far the content of a window goes is known, so it is drawn at once.
/// A behind-window visual effect view for the sidebar that never intercepts pointer events.
private final class _PassiveVisualEffectView: AppKit.NSVisualEffectView {
    override func hitTest(_ point: AppKit.NSPoint) -> AppKit.NSView? { nil }
}

private final class _TransformContainerLayer: CALayer {
    override init() {
        super.init()
        isGeometryFlipped = true
        zPosition = 0
    }
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { nil }
    override func action(forKey event: String) -> (any CAAction)? { nil }
}

private final class _TransformClipLayer: CALayer {
    override init() {
        super.init()
        isGeometryFlipped = true
    }
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { nil }
    override func action(forKey event: String) -> (any CAAction)? { nil }
}

private final class _TransformedGroupSession {
    let containerLayer = _TransformContainerLayer()
    let clipLayer = _TransformClipLayer()
    let groupLayer = _WindowContentLayer()
    let group: RenderDisplayList
    let groupBounds: RenderRect
    let layerScale: CGFloat
    var backShown: RenderDisplayList?

    init(group: RenderDisplayList, groupBounds: RenderRect, layerScale: CGFloat) {
        self.group = group
        self.groupBounds = groupBounds
        self.layerScale = layerScale
        groupLayer.isGeometryFlipped = true
        groupLayer.zPosition = 0
        groupLayer.anchorPoint = .zero
        groupLayer.contentsScale = layerScale
        groupLayer.bounds = CoreGraphics.CGRect(x: 0, y: 0, width: groupBounds.width, height: groupBounds.height)
        groupLayer.position = .zero
        clipLayer.addSublayer(groupLayer)
        containerLayer.addSublayer(clipLayer)
    }

    func removeFromSuperlayer() {
        containerLayer.removeFromSuperlayer()
    }
}

private final class _WindowContentLayer: CALayer {
    var paint: ((CoreGraphics.CGContext) -> Void)?
    /// What it shows, or `nil` when all of it has to be drawn again.
    var shown: RenderDisplayList?
    /// Whether the view has just drawn the same in a picture of it, which AppKit adds its layers to.
    var isInPicture = false

    override init() {
        super.init()
        contentsFormat = .RGBA8Uint
        zPosition = -1
    }

    override init(layer: Any) { super.init(layer: layer) }

    required init?(coder: NSCoder) { nil }

    override func draw(in context: CoreGraphics.CGContext) { paint?(context) }

    override func render(in context: CoreGraphics.CGContext) {
        if isInPicture { isInPicture = false } else { super.render(in: context) }
    }

    override func action(forKey event: String) -> (any CAAction)? { nil }
}
#endif

/// The graph of all the hosted views, so that what a window, a panel or a toolbar shows can read the state of another
/// view, and follows it.
@MainActor private enum _HostedGraph {
    static let shared = Graph()
}

/// Coalesces asynchronous redraws across all `NSHostingView` instances and flushes them in creation order so a
/// presenting window always updates before its attached sheets, independent of Combine subscriber iteration order
/// [O: AtomicUI/Probes, `restaurant`].
@MainActor private enum _PendingHostingRedraws {
    private static var nextOrder: UInt64 = 0
    private static var entries: [(order: UInt64, flush: @MainActor () -> Void)] = []
    private static var activeOrders: Set<UInt64> = []
    private static var scheduled = false

    static func allocateOrder() -> UInt64 {
        nextOrder &+= 1
        return nextOrder
    }

    static func isActive(_ order: UInt64) -> Bool {
        activeOrders.contains(order)
    }

    static func begin(_ order: UInt64) {
        activeOrders.insert(order)
    }

    static func end(_ order: UInt64) {
        activeOrders.remove(order)
    }

    static func enqueue(order: UInt64, flush: @escaping @MainActor () -> Void) {
        entries.append((order, flush))
        scheduleDrainIfNeeded()
    }

    private static func scheduleDrainIfNeeded() {
        guard !scheduled else { return }
        scheduled = true
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                scheduled = false
                let batch = entries.sorted { $0.order < $1.order }
                entries.removeAll(keepingCapacity: true)
                for entry in batch { entry.flush() }
            }
        }
    }

    /// Flushes any pending hosting views created before `order` so a presenting window updates before its sheet
    /// begins a follow-up pass triggered by a shared model write [O: AtomicUI/Probes, `restaurant`].
    /// Entries whose hosting view is already inside `renderPass()` are deferred to the next run-loop turn to
    /// prevent unbounded recursive re-entrancy (e.g. a window toolbar hosting view flushing its owning window).
    static func flushEarlier(before order: UInt64) {
        guard entries.contains(where: { $0.order < order && !activeOrders.contains($0.order) }) else { return }
        var earlier: [(order: UInt64, flush: @MainActor () -> Void)] = []
        var later: [(order: UInt64, flush: @MainActor () -> Void)] = []
        for entry in entries {
            if entry.order < order && !activeOrders.contains(entry.order) {
                earlier.append(entry)
            } else {
                later.append(entry)
            }
        }
        entries = later
        if !entries.isEmpty { scheduleDrainIfNeeded() }
        for entry in earlier.sorted(by: { $0.order < $1.order }) { entry.flush() }
    }
}

/// An AppKit view that hosts a SwiftUI view hierarchy (`SwiftUI.NSHostingView`).
@MainActor @preconcurrency
open class NSHostingView<Content: View>: _KeyboardInputView, @unchecked Sendable {
    public var rootView: Content {
        didSet {
            if graphHost != nil, let input = rootViewInput {
                input.value = rootView
            }
            rendererHost?.invalidateProperties(.rootView, mayDeferUpdate: false)
            markContentStale()
        }
    }

    @_spi(Host) public private(set) var graphHost: GraphHost?
    private var rendererHost: HeadlessViewRenderer?
    private var rootViewInput: Attribute<Content>?
    @_spi(Host) public private(set) var currentLayoutOutput: WeakAttribute<LayoutComputer>?
    @_spi(Host) public private(set) var currentDisplayListOutput: WeakAttribute<DisplayList>?

    public init(rootView: Content) {
        self.rootView = rootView
        super.init(frame: .zero)
        #if os(macOS)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        #endif
        setupHost()
    }

    /// The content of a window of a scene: the scene says how large the window may be, and what the content asks of the
    /// window is done.
    convenience init(inScene rootView: Content) {
        self.init(rootView: rootView)
        #if os(macOS)
        sizingOptions = []
        sceneBridgingOptions = .all
        #endif
    }

    /// A view that what holds it gives a size to.
    convenience init(unsized rootView: Content) {
        self.init(rootView: rootView)
        frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        #if os(macOS)
        staysInWindow = false
        sizingOptions = []
        #endif
    }

    #if os(macOS)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) must be implemented in a subclass and call super.init(coder:, rootView:)")
    }

    /// A view that comes from a nib or a storyboard, with its content.
    public init?(coder: NSCoder, rootView: Content) {
        self.rootView = rootView
        super.init(coder: coder)
        setupHost()
    }
    #endif

    public override init(frame: NSRect) {
        fatalError("init(frame:) has not been implemented. Use init(rootView:)")
    }

    #if os(Windows)
    isolated deinit {
        animationTimer?.cancel()
        animationTimer = nil
        frameLink?.invalidate()
        longPressTimer?.invalidate()
        longPressTimer = nil
        windowsUiaPending?.cancel()
        windowsUiaPending = nil
        hideHelp()
        unregisterDraggedTypes()
    }
    #else
    deinit {
        animationTimer?.cancel()
        animationTimer = nil
        // It keeps what it calls until then.
        frameLink?.invalidate()
        longPressTimer?.invalidate()
        longPressTimer = nil
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
    #endif

    #if os(macOS)
    open override func makeBackingLayer() -> CALayer {
        let layer = super.makeBackingLayer()
        // Before the class is changed, which leaves the format as it is.
        layer.contentsFormat = .RGBA8Uint
        MainThreadLayer.convert(layer)
        return layer
    }
    #endif

    private func setupHost() {
        let host = GraphHost(sharedGraph: _HostedGraph.shared)
        var hostPreferenceKeys: [ObjectIdentifier] = [
            ObjectIdentifier(PreferredColorSchemeKey.self),
            ObjectIdentifier(_ExternalEventsKey.self),
            ObjectIdentifier(_SplitViewWindowChromeKey.self),
            ObjectIdentifier(_WindowTitleBarHiddenPreferenceKey.self),
            ObjectIdentifier(WindowBehaviorsKey.self),
            ObjectIdentifier(ToolbarItemsKey.self),
            ObjectIdentifier(ToolbarSettingsKey.self),
            ObjectIdentifier(_SplitToolbarKey.self),
            ObjectIdentifier(NavigationTitleKey.self),
            ObjectIdentifier(NavigationSubtitleKey.self),
            ObjectIdentifier(NavigationDocumentKey.self),
        ]
        #if os(macOS)
        hostPreferenceKeys.append(contentsOf: [
            ObjectIdentifier(CommandActionsKey.self),
            ObjectIdentifier(_ServicesKey.self),
        ])
        #endif
        host.registerHostPreferences(hostPreferenceKeys)
        self.graphHost = host
        connectPresentation(to: host)
        self.rendererHost = HeadlessViewRenderer(host: host)
        #if os(macOS)
        _setHeldModifiers { EventModifiers(NSEvent.modifierFlags) }
        // Lay text out with the fonts it is drawn with.
        host.data.environment.value.textMeasurer = SystemTextMeasurer()
        host.data.environment.value.colorScheme = systemColorScheme
        host.data.environment.value.colorSchemeContrast = Self.systemContrast
        host.data.environment.value._systemAccent = Color(nsColor: .controlAccentColor)
        NotificationCenter.default.addObserver(
            self, selector: #selector(systemColorsChanged), name: NSColor.systemColorsDidChangeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(systemContrastChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        host.data.environment.value.imageProvider = AppKitImages()
        host.data.environment.value._scrollIndicatorThickness = 8
        host.data.environment.value._scrollerGutter = Self.scrollerGutter
        NotificationCenter.default.addObserver(
            self, selector: #selector(scrollerStyleChanged), name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
        host.beginDrag = { [weak self] drag in MainActor.assumeIsolated { self?.carry(drag) ?? false } }
        host.data.environment.value._systemPopoverHost = _SystemPopoverHost(view: self)
        host.data.environment.value._optionMenuPresenter = { [weak self] titles, selected, anchor, choose in
            MainActor.assumeIsolated {
                self?.presentMenu(titles, selected: selected, anchor: anchor, choose: choose)
            }
        }
        host.data.environment.value._actionMenuPresenter = { [weak self] entries in
            MainActor.assumeIsolated {
                self?.presentEntries(entries)
            }
        }
        #elseif os(Windows)
        setupForWindows(host)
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
            self.markContentStale()
        }

        // State may be written with no event behind it, as tasks do: draw it soon.
        host.onTransactionEnqueued = { [weak self] in
            self?.scheduleRedraw()
        }

        host.instantiateIfNeeded()
    }

    // MARK: - Animation

    /// The time animations are measured with, in seconds.
    var animationClock: () -> Double = { ProcessInfo.processInfo.systemUptime } {
        didSet { usesFrameTimes = false }
    }

    /// Whether the animations go by the times the display link gives, as in SwiftUI: not when a test sets the clock.
    private var usesFrameTimes = true

    /// The time of the frame being made: when the display link says it will be shown, or now without one.
    private func frameClock() -> Double {
        guard usesFrameTimes, let frameTime else { return animationClock() }
        return frameTime
    }

    /// What is drawn now: the display list, or a step on the way to it.
    private(set) var presentedItems: [DisplayListItem] = [] {
        didSet {
            #if os(macOS)
            hostingAccessibility.itemsChanged { [weak self] in _ = self?.accessibilityChildren() }
            #endif
        }
    }
    private var renderPassFresh = false

    #if os(macOS)
    private let hostingAccessibility = HostingAccessibility()

    open override func accessibilityChildren() -> [Any]? {
        hostingAccessibility.update(
            presentedItems, in: self,
            keyboard: _AccessibilityKeyboard(current: { [weak self] in self?.graphHost?.keyboardRegion },
                                             give: { [weak self] isGiven, region in
                guard let self else { return }
                if isGiven { window?.makeFirstResponder(self) }
                graphHost?.setKeyboard(isGiven, region: region)
            }, submit: { [weak self] in self?.graphHost?.send(.submit) }),
            platformChildren: { platformViews.accessibilityChildren(of: $0) }) { [weak self] in
            self?.renderPass()
            self?.needsDisplay = true
        }
    }

    /// The element that has the keyboard, which assistive technologies follow. AppKit's views answer for themselves.
    open override var accessibilityFocusedUIElement: Any? {
        nonisolated(unsafe) var focused: Any?
        // Assistive technologies are answered on the main thread.
        MainActor.assumeIsolated {
            guard window?.firstResponder === self else { return }
            _ = accessibilityChildren()
            focused = hostingAccessibility.focusedElement
        }
        return focused ?? super.accessibilityFocusedUIElement
    }

    /// The AppKit views in the hierarchy.
    private let platformViews = _PlatformViewStack()
    /// What of `presentedItems` this view draws itself: all of it, or only what is behind the AppKit views.
    private var backItems: [DisplayListItem] = []

    /// Moves the AppKit views to where `presentedItems` has them.
    private func placePlatformViews() {
        backItems = platformViews.update(presentedItems, in: self) { [weak self] list in self?.render(list) }
    }

    open override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        guard let hit, !platformViews.isEmpty else { return hit }
        let place = convert(point, from: superview)
        // What is drawn in front of an AppKit view and takes the pointer is found before it.
        let found = graphHost?.platformView(at: LayoutPoint(x: place.x, y: place.y)) as? _HostedPlatformView
        guard let view = found?.view else { return self }
        // A clip does not take it from the pointer, though the views that make the clip do.
        return hit.isDescendant(of: view) ? hit : view.hitTest(view.superview?.convert(place, from: self) ?? place) ?? self
    }

    /// The room the scroll bars of the system take beside what they scroll: none when they float over it.
    private static var scrollerGutter: Double {
        let style = NSScroller.preferredScrollerStyle
        return style == .legacy ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: style) : 0
    }

    @objc private func scrollerStyleChanged(_ notification: Notification) {
        graphHost?.data.environment.value._scrollerGutter = Self.scrollerGutter
        renderPassFresh = false
        needsLayout = true
        needsDisplay = true
    }

    /// Whether it was in a window or in another view and is not any more, so that its views are gone too.
    private var hasLeft = false

    /// Tells the views that they went away when nothing holds this view any more, as SwiftUI does. Closing or hiding the
    /// window does not.
    private func updatePresence(isHeld: Bool) {
        if isHeld {
            guard hasLeft else { return }
            hasLeft = false
            renderPassFresh = false
            needsLayout = true
        } else if !hasLeft {
            hasLeft = true
            graphHost?.endLifecycle()
        }
    }

    open override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        updatePresence(isHeld: superview != nil)
    }

    open override func setFrameOrigin(_ newOrigin: NSPoint) {
        super.setFrameOrigin(newOrigin)
        // The global coordinate space starts at the corner of the window.
        needsLayout = true
    }

    /// Where the top left corner is from that of the window, title bar included.
    private var originInWindow: LayoutPoint {
        guard let window else { return .zero }
        let corner = convert(NSPoint.zero, to: nil)
        return LayoutPoint(x: corner.x, y: window.frame.height - corner.y)
    }

    /// Whether drawing it again would change nothing, as far as its graph and its place in the window tell.
    var isUpToDate: Bool {
        guard let host = graphHost, !needsLayout else { return false }
        return !host.hasPendingTransactions && !host.needsTransaction && host.rootOrigin == originInWindow
            && host.safeArea == windowSafeArea
    }

    /// How the content was last laid out.
    var layoutComputer: LayoutComputer? {
        guard let host = graphHost, let output = currentLayoutOutput else { return nil }
        return host.readWeakRootOutput(output)
    }

    /// Shows the menus of pickers. Tests replace it.
    var optionMenuPresenter: ((_ titles: [String], _ selected: Int?, _ choose: @escaping (Int) -> Void) -> Void)? {
        didSet {
            graphHost?.data.environment.value._optionMenuPresenter = optionMenuPresenter.map { present in
                { titles, selected, _, choose in present(titles, selected, choose) }
            }
        }
    }
    #endif

    /// Shows menus of actions in place of the native menu. Tests replace it.
    var actionMenuPresenter: _ActionMenuPresenter?

    /// The last native conversion/execution failure, cleared after a successful frame.
    @_spi(Host) public private(set) var renderingError: String?

    private var animator = DisplayListAnimator()
    /// The frame asked for with a timer, and when.
    nonisolated(unsafe) private var animationTimer: DispatchWorkItem?
    private var animationTimerDate: Date?

    nonisolated(unsafe) private var longPressTimer: Foundation.Timer?
    private var scheduledLongPressDeadline: Double?

    private func scheduleLongPress() {
        let deadline = graphHost?.longPressDeadline
        guard deadline != scheduledLongPressDeadline else { return }
        longPressTimer?.invalidate()
        longPressTimer = nil
        scheduledLongPressDeadline = deadline
        guard let deadline else { return }
        let timer = Foundation.Timer(timeInterval: max(0.001, deadline - animationClock()), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.scheduledLongPressDeadline = nil
                self.longPressTimer = nil
                self.renderPass()
                self.needsDisplay = true
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        longPressTimer = timer
    }

    // MARK: - What both systems share

    /// The graph changed: what the views show has to be laid out and drawn again.
    private func markContentStale() {
        renderPassFresh = false
        #if os(macOS)
        needsLayout = true
        #elseif os(Windows)
        needsDisplay = true
        #endif
    }

    /// Where the pointer is, in the coordinates of the views.
    private func pointerPoint(_ event: NSEvent) -> LayoutPoint {
        let location = convert(event.locationInWindow, from: nil)
        return LayoutPoint(x: location.x, y: location.y)
    }

    /// Whether another drag of the pointer is already queued: a newer one will draw, so this one can leave the drawing
    /// to it, and fast scrollbar and slider drags stay with the pointer without falling behind.
    private func hasQueuedDragEvent() -> Bool { hasQueued(.leftMouseDragged) }

    private func hasQueued(_ mask: NSEvent.EventTypeMask) -> Bool {
        #if os(Windows)
        return NSApplication.shared.nextEvent(matching: mask, until: .distantPast, inMode: .default, dequeue: false) != nil
        #else
        return AppKit.NSApp?.nextEvent(matching: mask, until: .distantPast, inMode: .default, dequeue: false) != nil
        #endif
    }

    /// Sends a text input to the views, and draws again when they took it.
    @discardableResult
    func sendTextInput(_ input: TextInputEvent) -> Bool {
        renderPass()
        guard graphHost?.send(input) == true else { return false }
        renderPass()
        needsDisplay = true
        return true
    }

    /// The editing menu of the selected text: cutting, copying, pasting and selecting all, when there is something to do.
    private func contextEditingEntries() -> [_MenuEntry] {
        renderPass()
        needsDisplay = true
        var editing: [_MenuEntry] = []
        if graphHost?.selectedText() != nil {
            if canEditText {
                #if os(macOS)
                editing.append(.action(title: "Cut", action: { [weak self] in self?.cut(nil) }))
                #elseif os(Windows)
                editing.append(.action(title: "Cut", action: { [weak self] in self?.cut() }))
                #endif
            }
            #if os(macOS)
            editing.append(.action(title: "Copy", action: { [weak self] in self?.copy(nil) }))
            #elseif os(Windows)
            editing.append(.action(title: "Copy", action: { [weak self] in self?.copy() }))
            #endif
        }
        #if os(macOS)
        let pasteHasString = pasteboard.string(forType: .string) != nil
        #elseif os(Windows)
        let pasteHasString = NSPasteboard.general.string(forType: .string) != nil
        #endif
        if canEditText, pasteHasString {
            #if os(macOS)
            editing.append(.action(title: "Paste", action: { [weak self] in self?.paste(nil) }))
            #elseif os(Windows)
            editing.append(.action(title: "Paste", action: { [weak self] in self?.paste() }))
            #endif
        }
        #if os(macOS)
        editing.append(.action(title: "Select All", action: { [weak self] in self?.selectAll(nil) }))
        #elseif os(Windows)
        editing.append(.action(title: "Select All", action: { [weak self] in self?.sendTextInput(.selectAll) }))
        #endif
        return editing
    }

    /// Puts the keyboard in the first field of the views, as a window does when it is shown.
    func focusFirstField() {
        guard graphHost?.hasFocusedView == false else { return }
        sendTextInput(.focusNext)
        #if os(macOS)
        takeKeyboard()
        #endif
    }

    /// Whether frames are being asked for.
    var isAnimationRunning: Bool {
        animationTimer != nil || frameLink?.isPaused == false
    }

    /// Whether two item arrays share the exact same contiguous storage buffer.
    static func sameBuffer(_ a: [DisplayListItem], _ b: [DisplayListItem]) -> Bool {
        guard a.count == b.count else { return false }
        if a.isEmpty { return true }
        return a.withUnsafeBufferPointer { ab in
            b.withUnsafeBufferPointer { bb in ab.baseAddress == bb.baseAddress }
        }
    }

    /// Makes the items to draw from the drawing there is now, with the animation its changes were made with.
    private func present(_ displayList: DisplayList, of host: GraphHost, resolveDeferred: Bool = true) {
        animator.waits = host.isMoving
        var items = displayList.items
        if resolveDeferred, host.hasDeferredPaths {
            for index in items.indices where items[index].hasDeferredPath {
                items[index].resolveDeferredPath()
            }
            host.hasPresentedDeferredPaths = true
        }
        let next = animator.items(
            for: items, transaction: host.takeChangeTransaction(), at: frameClock())
        if !Self.sameBuffer(presentedItems, next) {
            presentedItems = next
        }
    }

    /// Lets the host tell the views that leave with an animation once it is over, and the changes made in different
    /// transactions be animated each its own way.
    private func connectPresentation(to host: GraphHost) {
        host.presentation = DrawingPresentation(show: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let host = self.graphHost, let output = self.currentDisplayListOutput,
                      let list: DisplayList = host.readWeakRootOutput(output) else { return }
                self.present(list, of: host, resolveDeferred: false)
            }
        }, isLeaving: { [weak self] view in
            MainActor.assumeIsolated { self?.animator.isLeaving(view) ?? false }
        }, leaving: { [weak self] in
            MainActor.assumeIsolated { self?.animator.leaving }
        })
    }

    /// Brings `presentedItems` up to date, and keeps a clock running while they move.
    private func advanceAnimations() {
        guard let host = graphHost,
              let weakDisplayList = currentDisplayListOutput,
              let displayList: DisplayList = host.readWeakRootOutput(weakDisplayList) else {
            return
        }
        present(displayList, of: host)
        if !animator.isAnimating, host.stopDrawingHiddenViews(at: Time(seconds: 0)),
           let list = host.readWeakRootOutput(weakDisplayList) {
            presentedItems = animator.items(for: list.items, transaction: Transaction(), at: frameClock())
        }
        host.finishDepartures()

        #if os(macOS)
        placePlatformViews()
        #endif

        scheduleFrames()
    }

    // MARK: - Frames

    /// What makes the frames while something moves, or a view asked for a date soon: the refreshes of the screen, as
    /// SwiftUI's hosting view does with a display link.
    nonisolated(unsafe) private var frameLink: CADisplayLink?
    /// When the frame being made will be shown, in the seconds of `animationClock` and as a date.
    private var frameTime: Double?
    private var frameDate: Date?

    /// Asks for the next frame when the views want one: at the next refresh of the screen when it is near, as SwiftUI
    /// does, and with a timer when it is a quarter of a second away or more, or when the view is in no window.
    private func scheduleFrames() {
        let wantsFrame = animator.isAnimating || graphHost?.isMoving == true
        guard let next = wantsFrame ? Date.distantPast : graphHost?.nextUpdate else { return stopFrames() }
        if window == nil || next.timeIntervalSinceNow >= 0.25 {
            pauseFrameLink()
            // Without a screen, no more than 60 frames a second.
            let fireDate = window == nil ? max(next, Date(timeIntervalSinceNow: 1.0 / 60)) : next
            if animationTimer != nil, let animationTimerDate, abs(animationTimerDate.timeIntervalSince(fireDate)) < 0.001 {
                return
            }
            animationTimer?.cancel()
            // On the main queue, which runs while menus are open or the window is being resized too.
            let timer = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.animationTimer = nil
                    self.showFrame()
                    // A frame the pacer left out asks for the next one here.
                    if self.animationTimer == nil, self.frameLink?.isPaused != false { self.scheduleFrames() }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + max(0, fireDate.timeIntervalSinceNow), execute: timer)
            animationTimer = timer
            animationTimerDate = fireDate
        } else {
            animationTimer?.cancel()
            animationTimer = nil
            if frameLink == nil {
                let link = displayLink { [weak self] link in self?.frameLinkFired(link) }
                link.add(to: .main, forMode: .common)
                frameLink = link
            }
            frameLink?.isPaused = false
        }
    }

    private func frameLinkFired(_ link: CADisplayLink) {
        frameTime = link.targetTimestamp
        // It fires at a refresh; the frame is shown at the next one.
        frameDate = Date(timeIntervalSinceNow: max(0, link.targetTimestamp - link.timestamp))
        showFrame()
    }

    /// Makes the next frame.
    private func showFrame() {
        #if os(Windows)
        showNextFrame()
        #else
        // A view that asked for this frame is worked out again now, as when its state changes.
        if graphHost?.wakesViews(shownAt: frameDate ?? Date()) == true {
            renderPass()
        } else {
            advanceAnimations()
        }
        // The pass is not skipped: views that animate their own data (`Animatable`) draw each step, and
        // their last one, only when the graph is updated, even if nothing on screen moves.
        needsDisplay = true
        #endif
    }

    private func pauseFrameLink() {
        frameLink?.isPaused = true
        frameTime = nil
        frameDate = nil
    }

    private func stopFrames() {
        pauseFrameLink()
        animationTimer?.cancel()
        animationTimer = nil
    }

    private var redrawScheduled = false
    private let redrawOrder = _PendingHostingRedraws.allocateOrder()
    private var isDrawing = false

    nonisolated private func scheduleRedraw() {
        MainActor.assumeIsolated {
            guard !redrawScheduled else { return }
            redrawScheduled = true
            _PendingHostingRedraws.enqueue(order: redrawOrder) { [weak self] in
                guard let self, self.redrawScheduled else { return }
                self.redrawScheduled = false
                #if os(Windows)
                if (self.window?.windowNumber ?? 0) > 0 {
                    self.renderPassFresh = false
                    self.needsDisplay = true
                    return
                }
                #endif
                self.renderPass()
                self.needsDisplay = true
            }
        }
    }

    /// A transient presentation can share the control emphasis of its presenting window.
    weak var controlActivationWindow: NSWindow?

    /// Presses what has this shortcut in the views, and draws again: it is how a window hands its Escape to a sheet.
    func performShortcut(_ shortcut: _KeyShortcut) -> Bool {
        renderPass()
        guard graphHost?.perform(shortcut) == true else { return false }
        renderPass()
        needsDisplay = true
        return true
    }

    #if os(macOS)
    open override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: NSApplication.didBecomeActiveNotification, object: nil)
        if let window {
            NotificationCenter.default.addObserver(self, selector: #selector(cancelPendingLongPress),
                name: NSWindow.didResignKeyNotification, object: window)
            NotificationCenter.default.addObserver(self, selector: #selector(cancelPendingLongPress),
                name: NSApplication.didResignActiveNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(windowActivationChanged),
                name: NSWindow.didBecomeKeyNotification, object: window)
            NotificationCenter.default.addObserver(self, selector: #selector(windowActivationChanged),
                name: NSApplication.didBecomeActiveNotification, object: nil)
            if let presenter = controlActivationWindow, presenter !== window {
                NotificationCenter.default.addObserver(self, selector: #selector(windowActivationChanged),
                    name: NSWindow.didBecomeKeyNotification, object: presenter)
                NotificationCenter.default.addObserver(self, selector: #selector(windowActivationChanged),
                    name: NSWindow.didResignKeyNotification, object: presenter)
            }
            updateControlActiveState()
        } else {
            sidebarBackdropView?.removeFromSuperview()
            sidebarBackdropView = nil
        }
        updateDisplayScale()
        windowReference.window = window
        if let host = graphHost, host.data.environment.value._windowReference == nil {
            host.data.environment.value._windowReference = windowReference
        }
        if window == nil {
            graphHost?.cancelLongPress()
            _ = graphHost?.cancelGestureInteractions()
            scheduleLongPress()
        }
        updatePresence(isHeld: window != nil)
        if window != nil {
            layout()
            // What asked for the focus before there was a window.
            if window?.firstResponder === window { takeKeyboard() }
        }
    }

    /// Makes the window send the keys here once one of the views has the focus, with no click needed.
    private func takeKeyboard() {
        guard graphHost?.hasFocusedView == true, let window, window.firstResponder !== self else { return }
        window.makeFirstResponder(self)
    }

    /// Whether the window has the appearance of a scheme its views asked for.
    private var setsWindowAppearance = false

    @objc private func windowActivationChanged(_ notification: Notification) {
        if updateControlActiveState() { needsLayout = true; needsDisplay = true }
    }

    /// The state of the controls in a window: of the key window, of another window of the app that is in front, or of
    /// a window of an app behind (`SwiftUI.ControlActiveState`).
    static func controlActiveState(isKeyWindow: Bool, isAppActive: Bool) -> ControlActiveState {
        isKeyWindow ? .key : isAppActive ? .active : .inactive
    }

    open override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        drawAllAgain()
        if updateDisplayScale() { needsLayout = true; needsDisplay = true }
    }

    /// Pixels per point of the image the view is drawn into, when it is not for a screen.
    var imageScale: CGFloat? {
        didSet { updateDisplayScale() }
    }

    /// Tells the views how many pixels a point of their screen has, so that they lay out and draw on whole pixels.
    @discardableResult
    func updateDisplayScale() -> Bool {
        guard let host = graphHost else { return false }
        let scale = imageScale ?? window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 1
        guard host.data.environment.value.displayScale != scale else { return false }
        host.data.environment.value.displayScale = scale
        return true
    }

    /// Tells the views whether their window is the key one.
    @discardableResult
    func updateControlActiveState() -> Bool {
        guard let window, let host = graphHost else { return false }
        let isKey = window.isKeyWindow || controlActivationWindow?.isKeyWindow == true
        let state = Self.controlActiveState(isKeyWindow: isKey, isAppActive: NSApp?.isActive ?? false)
        guard host.data.environment.value.controlActiveState != state else { return false }
        host.data.environment.value.controlActiveState = state
        return true
    }

    /// Gives the window the color scheme its views ask for, when this view is the window's content. An appearance the
    /// app gave the window itself is left alone until a view asks for a scheme.
    private func updateWindowAppearance() -> Bool {
        guard let window, window.contentView === self, let host = graphHost else { return false }
        let wanted = (host.readRootPreference(PreferredColorSchemeKey.self) ?? nil).flatMap {
            NSAppearance(named: $0 == .dark ? .darkAqua : .aqua)
        }
        guard wanted != nil || setsWindowAppearance, window.appearance?.name != wanted?.name else { return false }
        setsWindowAppearance = wanted != nil
        window.appearance = wanted
        let scheme = systemColorScheme
        guard host.data.environment.value.colorScheme != scheme else { return false }
        host.data.environment.value.colorScheme = scheme
        return true
    }

    @objc private func cancelPendingLongPress(_ notification: Notification) {
        isDraggingPointer = false
        // The controls lose their color, with or without a gesture to cancel.
        if updateControlActiveState() { needsLayout = true; needsDisplay = true }
        let cancelledGesture = graphHost?.cancelGestureInteractions() == true
        if graphHost?.cancelLongPress() == true || cancelledGesture {
            renderPass()
            needsDisplay = true
        } else {
            updateHelpTags()
            updateDropTypes()
        }
        scheduleLongPress()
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
        #if os(macOS)
        if let backdrop = sidebarBackdropView {
            backdrop.frame = AppKit.NSRect(x: 0, y: 0, width: backdrop.frame.width, height: newSize.height)
        }
        if windowLimits != nil, window?.contentView === self {
            DispatchQueue.main.async { [weak self] in self?.limitWindow() }
        }
        #endif
    }

    // MARK: - Size

    /// What the view says of its size to Auto Layout and to the window it is the content of
    /// (`SwiftUI.NSHostingView.sizingOptions`).
    public var sizingOptions: NSHostingSizingOptions = .standardBounds {
        didSet {
            guard sizingOptions != oldValue else { return }
            sizedEngine = nil
            updateSizes()
            invalidateIntrinsicContentSize()
        }
    }
    /// What is done in the window with what the views ask of it, such as a title or the items of a toolbar
    /// (`SwiftUI.NSHostingView.sceneBridgingOptions`). It has to be the content of the window.
    public var sceneBridgingOptions: NSHostingSceneBridgingOptions = [] {
        didSet { if sceneBridgingOptions != oldValue { needsLayout = true } }
    }
    /// The safe areas of the window the views are kept out of (`SwiftUI.NSHostingView.safeAreaRegions`).
    public var safeAreaRegions: SafeAreaRegions = .all {
        didSet { if safeAreaRegions != oldValue { needsLayout = true } }
    }
    /// Whether it may be behind the title bar of a window that is not its own.
    private var staysInWindow = true

    open override var additionalSafeAreaInsets: NSEdgeInsets {
        didSet { needsLayout = true }
    }

    /// The room the views leave at the edges. A split view that is the whole window has its own under the title bar.
    private var windowSafeArea: LayoutInsets {
        guard staysInWindow, window != nil, safeAreaRegions.contains(.container), !appliedSplitWindowChrome else { return .zero }
        let insets = safeAreaInsets
        return LayoutInsets(top: insets.top, leading: insets.left, bottom: insets.bottom, trailing: insets.right)
    }

    /// The size the views and the room they leave take when they are offered `proposal`.
    private func size(of engine: LayoutEngineBox, _ proposal: ProposedLayoutSize) -> LayoutSize {
        guard let insets = graphHost?.safeArea, insets != .zero else { return engine.size(proposal) }
        let size = engine.size(ProposedLayoutSize(width: proposal.width.map { max(0, $0 - insets.horizontal) },
                                                  height: proposal.height.map { max(0, $0 - insets.vertical) }))
        return LayoutSize(width: size.width + insets.horizontal, height: size.height + insets.vertical)
    }

    /// The layout the sizes were last worked out for.
    private weak var sizedEngine: LayoutEngineBox?
    private var sizeLimits: [AppKit.NSLayoutConstraint] = []
    /// How small and how large the window it is the content of can be.
    private var windowLimits: (least: NSSize?, most: NSSize?)?
    private var idealSize: NSSize?
    /// How the window of a scene follows the size of what it shows; nil in the windows an app makes itself.
    var resizability: WindowResizability? {
        didSet {
            guard resizability != oldValue else { return }
            sizedEngine = nil
            updateSizes()
        }
    }
    /// Told of the size the content takes when it is offered none.
    var onIdealSize: ((NSSize) -> Void)?

    private func contentSize(_ proposal: ProposedLayoutSize) -> NSSize {
        let size = calculateFittingSize(proposal: proposal)
        return NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
    }

    open override var intrinsicContentSize: NSSize {
        sizingOptions.contains(.intrinsicContentSize) ? contentSize(.unspecified)
            : NSSize(width: AppKit.NSView.noIntrinsicMetric, height: AppKit.NSView.noIntrinsicMetric)
    }

    open override var fittingSize: NSSize {
        sizingOptions.contains(.intrinsicContentSize) ? contentSize(.unspecified) : .zero
    }

    /// Whether Auto Layout gives the view its size, and not its frame.
    private var usesAutoLayout: Bool { superview != nil && !translatesAutoresizingMaskIntoConstraints }

    /// Brings what is said of the size up to date with what was laid out.
    private func updateSizes() {
        guard !sizingOptions.isEmpty || !sizeLimits.isEmpty || onIdealSize != nil || resizability != nil,
              let engine = layoutComputer?.engine, engine !== sizedEngine else { return }
        let isContent = window?.contentView === self
        guard usesAutoLayout || isContent || onIdealSize != nil else { return }
        sizedEngine = engine
        func size(_ proposal: ProposedLayoutSize) -> NSSize {
            let size = self.size(of: engine, proposal)
            return NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        }
        let ideal = size(.unspecified)
        if ideal != idealSize {
            idealSize = ideal
            onIdealSize?(ideal)
            if usesAutoLayout { invalidateIntrinsicContentSize() }
        }
        let isInScene = isContent && resizability != nil
        let least = isInScene || sizingOptions.contains(.minSize) ? size(.zero) : nil
        let most = isInScene && resizability == .contentSize || sizingOptions.contains(.maxSize) ? size(.infinity) : nil
        if usesAutoLayout {
            var limits: [AppKit.NSLayoutConstraint] = []
            func add(_ anchor: AppKit.NSLayoutDimension, _ least: Double?, _ most: Double?) {
                if let least { limits.append(anchor.constraint(greaterThanOrEqualToConstant: least)) }
                if let most, most.isFinite { limits.append(anchor.constraint(lessThanOrEqualToConstant: most)) }
            }
            add(widthAnchor, least.map { Double($0.width) }, most.map { Double($0.width) })
            add(heightAnchor, least.map { Double($0.height) }, most.map { Double($0.height) })
            let isSame = limits.count == sizeLimits.count
                && zip(limits, sizeLimits).allSatisfy { $0.constant == $1.constant && $0.relation == $1.relation }
            if !isSame {
                AppKit.NSLayoutConstraint.deactivate(sizeLimits)
                // The app may ask for another size: its own constraints are required.
                for limit in limits { limit.priority = AppKit.NSLayoutConstraint.Priority(999.9) }
                AppKit.NSLayoutConstraint.activate(limits)
                sizeLimits = limits
            }
        }
        windowLimits = isContent && (least != nil || most != nil) ? (least, most) : nil
        if windowLimits != nil { DispatchQueue.main.async { [weak self] in self?.limitWindow() } }
    }

    /// Keeps the window as large as its content can be.
    private func limitWindow() {
        guard let window, window.contentView === self, let (least, most) = windowLimits else { return }
        if let least { window.contentMinSize = least }
        if let most { window.contentMaxSize = most }
        if resizability == .contentSize, let least, let most {
            // A content of one size leaves nothing to drag.
            if least == most { window.styleMask.remove(.resizable) } else { window.styleMask.insert(.resizable) }
        }
        let size = frame.size
        let fitting = NSSize(width: max(least?.width ?? 0, min(size.width, most?.width ?? .infinity)),
                             height: max(least?.height ?? 0, min(size.height, most?.height ?? .infinity)))
        if fitting != size { window.setContentSize(fitting) }
    }

    /// Where the first line of text is, from the top (`NSView.firstBaselineOffsetFromTop`).
    open override var firstBaselineOffsetFromTop: CGFloat {
        baselines.first ?? .leastNormalMagnitude
    }

    /// Where the last line of text is, from the bottom (`NSView.lastBaselineOffsetFromBottom`).
    open override var lastBaselineOffsetFromBottom: CGFloat {
        baselines.last.map { frame.height - $0 } ?? .leastNormalMagnitude
    }

    /// Where the first and the last line of text are, from the top.
    private var baselines: (first: Double?, last: Double?) {
        let insets = graphHost?.safeArea ?? .zero
        let room = LayoutSize(width: max(0, frame.width - insets.horizontal), height: max(0, frame.height - insets.vertical))
        guard let lines = layoutComputer?.engine._baselines(in: room) else { return (nil, nil) }
        return (lines.first.map { $0 + insets.top }, lines.last.map { $0 + insets.top })
    }

    /// Where the middle of the first line of text is, for a container that aligns it. The view leaves it to the baselines.
    open var firstTextLineCenter: CGFloat? { nil }

    open override var isFlipped: Bool {
        true
    }

    open override var mouseDownCanMoveWindow: Bool {
        window?.contentView === self
    }

    open override func mouseDown(with event: NSEvent) {
        endPointerDragIfNeeded()
        window?.makeFirstResponder(self)
        // A click with Control is a secondary click.
        if event.modifierFlags.contains(.control) && openContextMenu(event) { return }
        super.mouseDown(with: event)
        handlePointerEvent(event)
    }

    open override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        drawAllAgain()
        let scheme = systemColorScheme
        guard let host = graphHost, host.data.environment.value.colorScheme != scheme else { return }
        host.data.environment.value.colorScheme = scheme
        needsLayout = true
        needsDisplay = true
    }

    /// The accent color was changed in System Settings.
    @objc private func systemColorsChanged(_ notification: Notification) {
        drawAllAgain()
        let accent = Color(nsColor: .controlAccentColor)
        guard let host = graphHost, host.data.environment.value._systemAccent != accent else { return }
        host.data.environment.value._systemAccent = accent
        needsLayout = true
        needsDisplay = true
    }

    private static var systemContrast: ColorSchemeContrast {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? .increased : .standard
    }

    /// The options of the screen were changed in the accessibility settings.
    @objc private func systemContrastChanged(_ notification: Notification) {
        guard let host = graphHost, host.data.environment.value.colorSchemeContrast != Self.systemContrast else { return }
        host.data.environment.value.colorSchemeContrast = Self.systemContrast
        needsLayout = true
        needsDisplay = true
    }

    private var systemColorScheme: ColorScheme {
        effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
    }

    open override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
            owner: self, userInfo: nil))
    }

    open override func mouseEntered(with event: NSEvent) {
        endPointerDragIfNeeded()
        super.mouseEntered(with: event)
        hover(at: event)
    }

    open override func mouseMoved(with event: NSEvent) {
        endPointerDragIfNeeded()
        super.mouseMoved(with: event)
        hover(at: event)
    }

    open override func mouseExited(with event: NSEvent) {
        endPointerDragIfNeeded()
        super.mouseExited(with: event)
        hover(at: nil)
    }

    /// Tells the views where the pointer is, or with `nil` that it has left.
    @discardableResult
    private func hover(at event: NSEvent?, deferRender: Bool = false) -> Bool {
        let point = event.map { pointerPoint($0) }
        if presentedItems.isEmpty { renderPass() }
        let changed = graphHost?.send(hoverAt: point) == true
        if !deferRender {
            if changed {
                renderPass()
                needsDisplay = true
            }
            updateCursor(at: point)
        }
        return changed
    }

    private func updateCursor(at point: LayoutPoint?) {
        // An AppKit view under the pointer sets its own.
        if let point, !platformViews.isEmpty, graphHost?.platformView(at: point) != nil { return }
        let cursor = point.flatMap { graphHost?.cursor(at: $0) } ?? .arrow
        switch cursor {
        case .arrow: AtomicKit.NSCursor.arrow.set()
        case .iBeam: AtomicKit.NSCursor.iBeam.set()
        case .pointingHand: AtomicKit.NSCursor.pointingHand.set()
        case .resizeLeftRight: AtomicKit.NSCursor.resizeLeftRight.set()
        case .resizeUpDown: AtomicKit.NSCursor.resizeUpDown.set()
        case .openHand: AtomicKit.NSCursor.openHand.set()
        case .closedHand: AtomicKit.NSCursor.closedHand.set()
        case .verticalIBeam: AppKit.NSCursor.iBeamCursorForVerticalLayout.set()
        case .crosshair: AppKit.NSCursor.crosshair.set()
        case .zoomIn: AppKit.NSCursor.zoomIn.set()
        case .zoomOut: AppKit.NSCursor.zoomOut.set()
        case .resizeLeft: AppKit.NSCursor.resizeLeft.set()
        case .resizeRight: AppKit.NSCursor.resizeRight.set()
        case .resizeUp: AppKit.NSCursor.resizeUp.set()
        case .resizeDown: AppKit.NSCursor.resizeDown.set()
        case .hidden: AppKit.NSCursor.setHiddenUntilMouseMoves(true)
        case let .image(image): (image.cursor as? AppKit.NSCursor ?? .arrow).set()
        }
    }

    open override func rightMouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if !openContextMenu(event) { super.rightMouseDown(with: event) }
    }

    open override func menu(for event: NSEvent) -> NSMenu? {
        contextMenu(at: event).map(nativeMenu) ?? super.menu(for: event)
    }

    /// Opens the menu of what was clicked, and returns whether it had one.
    private func openContextMenu(_ event: NSEvent) -> Bool {
        guard let entries = contextMenu(at: event) else { return false }
        presentEntries(entries)
        return true
    }

    /// The menu of what was clicked, if it has one.
    private func contextMenu(at event: NSEvent) -> [_MenuEntry]? {
        renderPass()
        guard let host = graphHost,
              let click = host.secondaryClick(at: pointerPoint(event)) else { return nil }
        switch click {
        case .menu(let menu):
            return menu
        case .textInput:
            return contextEditingEntries()
        }
    }

    open override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        let wasDragging = isDraggingPointer
        isDraggingPointer = false
        dragWatchdogTimer?.invalidate()
        dragWatchdogTimer = nil
        let handled = handlePointerEvent(event)
        if wasDragging && !handled {
            updateHelpTags()
            updateDropTypes()
        }
    }

    open override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        isDraggingPointer = true
        scheduleDragWatchdog()
        let pointerHandled = handlePointerEvent(event, deferRender: true)
        let hoverHandled = hover(at: event, deferRender: true)
        if pointerHandled || hoverHandled, !hasQueuedDragEvent() {
            renderPass()
            needsDisplay = true
        }
        updateCursor(at: pointerPoint(event))
    }

    private func endPointerDragIfNeeded() {
        dragWatchdogTimer?.invalidate()
        dragWatchdogTimer = nil
        guard isDraggingPointer else { return }
        isDraggingPointer = false
        updateHelpTags()
        updateDropTypes()
    }

    private func scheduleDragWatchdog() {
        dragWatchdogTimer?.invalidate()
        let timer = Foundation.Timer(timeInterval: 0.5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isDraggingPointer else { return }
                if AppKit.NSEvent.pressedMouseButtons == 0 {
                    self.endPointerDragIfNeeded()
                } else {
                    self.scheduleDragWatchdog()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        dragWatchdogTimer = timer
    }

    open override func magnify(with event: NSEvent) {
        if !handleTrackpad(.magnification, event: event, delta: event.magnification) {
            super.magnify(with: event)
        }
    }

    open override func rotate(with event: NSEvent) {
        if !handleTrackpad(.rotation, event: event, delta: -Double(event.rotation)) {
            super.rotate(with: event)
        }
    }

    private func handleTrackpad(_ kind: _TrackpadGestureKind, event: NSEvent, delta: Double) -> Bool {
        let location = convert(event.locationInWindow, from: nil)
        let point = LayoutPoint(x: location.x, y: location.y)
        if presentedItems.isEmpty { renderPass() }
        guard let host = graphHost else { return false }
        let phase = event.phase
        let taken: Bool
        if phase.isEmpty {
            let began = host.send(trackpad: kind, at: point, delta: 0, phase: .began)
            taken = host.send(trackpad: kind, at: point, delta: delta, phase: .ended) || began
        } else {
            let delivery: _TrackpadGesturePhase
            if phase.contains(.cancelled) { delivery = .cancelled }
            else if phase.contains(.ended) { delivery = .ended }
            else if phase.contains(.began) { delivery = .began }
            else if phase.contains(.changed) { delivery = .changed }
            else { return false }
            taken = host.send(trackpad: kind, at: point, delta: delta, phase: delivery)
        }
        if taken {
            renderPass()
            needsDisplay = true
        }
        return taken
    }

    open override func scrollWheel(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        // A wheel counts in lines, a trackpad in points.
        let step = event.hasPreciseScrollingDeltas ? 1.0 : _ScrollSettings.wheelLine
        let phase = event.momentumPhase.isEmpty ? event.phase : event.momentumPhase
        let scrollPhase: _ScrollWheelPhase
        if phase.contains(.ended) || phase.contains(.cancelled) {
            scrollPhase = event.momentumPhase.isEmpty ? .ended : .momentumEnded
        } else {
            scrollPhase = phase.isEmpty ? (event.hasPreciseScrollingDeltas ? .discrete : .lines) : event.momentumPhase.isEmpty ? .active : .momentum
        }
        if presentedItems.isEmpty { renderPass() }
        if graphHost?.send(
            scrollAt: LayoutPoint(x: location.x, y: location.y),
            deltaX: event.scrollingDeltaX * step, deltaY: event.scrollingDeltaY * step, phase: scrollPhase,
            time: animationClock()) == true {
            renderPass()
            needsDisplay = true
        } else {
            super.scrollWheel(with: event)
        }
    }

    fileprivate func presentMenu(
        _ titles: [String], selected: Int?, anchor: _OptionMenuAnchor, choose: @escaping (Int) -> Void
    ) {
        // A menu runs its own event loop, so it opens after the event that asked for it has been handled.
        // It runs on the main thread, where it was made.
        nonisolated(unsafe) let open = { self.openMenu(titles, selected: selected, anchor: anchor, choose: choose) }
        RunLoop.main.perform { MainActor.assumeIsolated { open() } }
    }

    /// Shows a menu of actions: through the presenter a test set, as plain titles to one that only takes titles, or as
    /// a native menu with its separators, headers, disabled items and submenus.
    fileprivate func presentEntries(_ entries: [_MenuEntry]) {
        if let custom = actionMenuPresenter {
            custom(entries)
            return
        }
        if let titlesOnly = optionMenuPresenter {
            let items = _MenuEntry.actions(in: entries)
            titlesOnly(items.map(\.title), nil) { index in
                if items.indices.contains(index) { items[index].action() }
            }
            return
        }
        nonisolated(unsafe) let open = { self.openMenu(entries) }
        RunLoop.main.perform { MainActor.assumeIsolated { open() } }
    }

    private func nativeMenu(_ entries: [_MenuEntry]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.items = _nativeMenuItems(for: entries)
        return menu
    }

    /// Where a pull-down `Menu` opens and how wide it should be at least: aligned to the leading bottom edge of its
    /// button and at least as wide as the button, matching native macOS `Menu` / `NSPopUpButton` pull-down behavior.
    /// For a split primary-action `Menu`, opens compactly under the trailing chevron segment instead.
    func actionMenuPlacement(at cursor: NSPoint) -> (origin: NSPoint, minimumWidth: CGFloat)? {
        func containsCursor(_ item: DisplayListItem) -> Bool {
            cursor.x >= item.frame.x && cursor.x <= item.frame.x + item.size.width
                && cursor.y >= item.frame.y && cursor.y <= item.frame.y + item.size.height
        }
        let anchor = presentedItems.last { item in
            if case let .control(ctrl)? = item.content,
               ctrl.kind == .pullDownButton || ctrl.kind == .popupButton || ctrl.kind == .pushButton {
                return containsCursor(item)
            }
            return false
        } ?? presentedItems.last { item in
            if case let .hitRegion(region)? = item.content, region.kind == .press {
                return containsCursor(item)
            }
            return false
        }
        guard let anchor else { return nil }
        // NSMenu.popUp aligns the first item to `origin.y`, adding ~5pt of top menu padding above it;
        // offset by +8pt so the menu's top border sits cleanly ~3-4pt below the button, as AppKit does.
        let y = anchor.frame.y + anchor.size.height + 8
        // A primary-action split Menu overlays a narrower press hitRegion over the label portion, leaving only the
        // trailing chevron exposed. When triggered from that chevron, anchor compactly under the chevron segment.
        let splitPrimary = presentedItems.last { item in
            guard case let .hitRegion(region)? = item.content, region.kind == .press else { return false }
            let sameRow = abs(item.frame.y - anchor.frame.y) <= 4 && abs(item.size.height - anchor.size.height) <= 8
            let rightEdge = item.frame.x + item.size.width
            return sameRow
                && item.frame.x >= anchor.frame.x - 4
                && rightEdge < anchor.frame.x + anchor.size.width - 4
                && cursor.x >= rightEdge - 1
                && cursor.y >= item.frame.y && cursor.y <= item.frame.y + item.size.height
        }
        if let splitPrimary {
            let chevronX = splitPrimary.frame.x + splitPrimary.size.width
            return (NSPoint(x: chevronX, y: y), 0)
        }
        return (NSPoint(x: anchor.frame.x, y: y), anchor.size.width)
    }

    private func openMenu(_ entries: [_MenuEntry]) {
        let menu = nativeMenu(entries)
        let cursor = window.map { convert($0.mouseLocationOutsideOfEventStream, from: nil) } ?? .zero
        if let placement = actionMenuPlacement(at: cursor) {
            menu.minimumWidth = placement.minimumWidth
            _ = menu.popUp(positioning: nil, at: placement.origin, in: self)
        } else {
            _ = menu.popUp(positioning: nil, at: cursor, in: self)
        }
        needsLayout = true
        needsDisplay = true
    }

    /// Where the menu of a pop-up button opens and how broad it is at least: as AppKit does, as broad as the button, with
    /// the option chosen over its title [O: `NSPopUpButton` in each control size].
    func optionMenuPlacement(for anchor: _OptionMenuAnchor) -> (origin: NSPoint, minimumWidth: CGFloat)? {
        let control = presentedItems.first {
            if case let .hitRegion(region)? = $0.content { return region.id == anchor.region && region.kind == .press }
            return false
        }
        guard let control else { return nil }
        let extra: (width: Double, top: Double) = switch anchor.controlSize {
        case .mini: (5, -2)
        case .small: (8, -2)
        case .regular: (7, -2)
        case .large, .extraLarge: (10, 2)
        }
        return (NSPoint(x: control.frame.x - 16, y: control.frame.y + extra.top), control.size.width + extra.width)
    }

    private func openMenu(_ titles: [String], selected: Int?, anchor: _OptionMenuAnchor, choose: @escaping (Int) -> Void) {
        let target = MenuChoice(choose: choose)
        let menu = NSMenu()
        for (index, title) in titles.enumerated() {
            let item = NSMenuItem(title: title, action: #selector(MenuChoice.pick(_:)), keyEquivalent: "")
            item.target = target
            item.tag = index
            item.state = index == selected ? .on : .off
            menu.addItem(item)
        }
        menu.font = .menuFont(ofSize: anchor.fontSize)
        let placement = optionMenuPlacement(for: anchor)
        if let placement { menu.minimumWidth = placement.minimumWidth }
        let location = placement?.origin ?? window.map { convert($0.mouseLocationOutsideOfEventStream, from: nil) } ?? .zero
        _ = menu.popUp(positioning: menu.item(at: selected ?? 0), at: location, in: self)
        needsLayout = true
        needsDisplay = true
    }

    override var canEditText: Bool { graphHost?.canEditFocusedText ?? false }

    override func selectedText() -> String? {
        graphHost?.selectedText()
    }

    override var hasFocusedView: Bool {
        graphHost.map { $0.hasFocusedView && !$0.hasKeyboardFocus } ?? false
    }

    override var hasKeyboard: Bool {
        graphHost?.hasKeyboardFocus ?? false
    }

    override func perform(_ shortcut: _KeyShortcut) -> Bool {
        performShortcut(shortcut)
    }

    override func sendKey(_ input: _KeyInput) -> Bool {
        renderPass()
        guard graphHost?.send(key: input) == true else { return false }
        renderPass()
        needsDisplay = true
        return true
    }

    override func sendDrag(_ event: _DragEvent) -> Bool {
        renderPass()
        let taken = graphHost?.send(drag: event) ?? false
        renderPass()
        needsDisplay = true
        return taken
    }

    /// The press the pointer is in, from which a drag begins.
    private var pressEvent: NSEvent?
    private var dragCarrier: _DragCarrier?
    /// True while a mouse drag is active, deferring tooltip and drop-type rebuilds until mouse up.
    private var isDraggingPointer = false
    /// Safety watchdog that resets `isDraggingPointer` if a matching `mouseUp` never reaches this view.
    private var dragWatchdogTimer: Foundation.Timer?
    /// Begins a drag of the system, in a window on the screen: elsewhere the drag stays in the view.
    var startDrag: (([NSDraggingItem], NSEvent, _DragCarrier) -> Void)?

    /// Hands a drag that begins here to the system, with a picture of what is dragged.
    private func carry(_ drag: _DragSession) -> Bool {
        guard let pressEvent, startDrag != nil || window?.isVisible == true else { return false }
        let carrier = _DragCarrier(drag.payload, isOfRows: drag.isOfRows)
        let items = drag.parts.map { draggingItem($0, isRow: drag.isOfRows) }
        dragCarrier = carrier
        carrier.onEnd = { [weak self] in self?.dragCarrier = nil }
        if let startDrag { startDrag(items, pressEvent, carrier) } else { beginDraggingSession(with: items, event: pressEvent, source: carrier) }
        return true
    }

    private func draggingItem(_ part: _DragPart, isRow: Bool) -> NSDraggingItem {
        let item = NSDraggingItem(pasteboardWriter: _DragCarrier.pasteboardItem(for: part.payload))
        let scale = window?.backingScaleFactor ?? 1
        item.draggingFrame = NSRect(x: (part.frame.minX * scale).rounded() / scale, y: (part.frame.minY * scale).rounded() / scale,
                                    width: part.frame.width, height: part.frame.height)
        let picture = part.preview.map { preview in
            _DragPreviewPicture.image(of: preview.view, in: preview.environment, appearance: effectiveAppearance,
                                      offering: part.bounds.size, scale: scale)
        } ?? (part.items.isEmpty ? nil : AtomicGraphics.MacBitmapRenderer.image(size: .init(width: part.bounds.width, height: part.bounds.height), scale: Double(scale), opaque: false) { context in
            let outer = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            // On the pixels it is drawn on in the window.
            context.translateBy(x: -(part.bounds.minX * scale).rounded() / scale, y: -(part.bounds.minY * scale).rounded() / scale)
            render(DisplayList(items: part.items))
            NSGraphicsContext.current = outer
        })
        item.imageComponentsProvider = {
            guard let picture else { return [] }
            let size = NSSize(width: CGFloat(picture.width) / scale, height: CGFloat(picture.height) / scale)
            let component = NSDraggingImageComponent(key: .icon)
            component.contents = NSImage(cgImage: picture, size: size)
            // In the middle of the view, whatever its size, or at the corner of a row.
            component.frame = NSRect(x: isRow ? 0 : (part.frame.width - size.width) / 2, y: isRow ? 0 : (part.frame.height - size.height) / 2,
                                     width: size.width, height: size.height)
            return [component]
        }
        return item
    }

    /// The types of what other apps drag that a view here takes.
    private var dropTypes: [String] = []
    private var lastDropTypesItems: [DisplayListItem]?

    /// Tells AppKit which types the views here take from other apps, when they changed.
    private func updateDropTypes() {
        if let last = lastDropTypesItems, Self.sameBuffer(last, presentedItems) { return }
        lastDropTypesItems = presentedItems
        let types = graphHost?.acceptedDropTypes() ?? []
            // What is dragged inside the app may be for its views alone.
            + (graphHost?.hasDropTargets == true ? [_DragCarrier.type.rawValue] : [])
        guard types != dropTypes else { return }
        dropTypes = types
        unregisterDraggedTypes()
        if !types.isEmpty { registerForDraggedTypes(types.map { NSPasteboard.PasteboardType($0) }) }
    }

    /// The help texts shown as tooltips, with where their views are.
    private(set) var helpTags: [(rect: NSRect, text: String)] = []
    /// AppKit keeps the owners of tooltips without retaining them.
    private var helpOwners: [HelpTagOwner] = []
    private var lastHelpTagsItems: [DisplayListItem]?

    /// Puts a tooltip over each view with a help text, when they changed.
    private func updateHelpTags() {
        if let last = lastHelpTagsItems, Self.sameBuffer(last, presentedItems) { return }
        lastHelpTagsItems = presentedItems
        let tags = (graphHost?.helpTags() ?? []).map {
            (rect: NSRect(x: $0.rect.origin.x, y: $0.rect.origin.y, width: $0.rect.width, height: $0.rect.height),
             text: $0.text)
        }
        guard !tags.elementsEqual(helpTags, by: { $0.rect == $1.rect && $0.text == $1.text }) else { return }
        removeAllToolTips()
        helpOwners = tags.map { HelpTagOwner($0.text) }
        for (tag, owner) in zip(tags, helpOwners) {
            addToolTip(tag.rect, owner: owner, userData: nil)
        }
        helpTags = tags
    }

    override func deliver(_ input: TextInputEvent) {
        sendTextInput(input)
    }
    #elseif os(Windows)
    /// A visual effect view behind the sidebar that never takes the pointer, as `_PassiveVisualEffectView` on the Mac.
    private final class _WindowsSidebarBackdrop: AtomicKit.NSVisualEffectView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
    /// What shows what is behind the window behind the sidebar, while there is a translucent one.
    private var windowsSidebarBackdrop: _WindowsSidebarBackdrop?
    private let windowsRenderer = WindowsRenderer(imageResolver: WindowsHostingRenderers.imageResolver)
    private let windowsFramePacer = _FramePacer()
    /// The views of AtomicKit that the views host, with what is drawn over them.
    private let platformViews = _WindowsPlatformViewStack()
    /// What draws what is behind the views of the platform, when there are any.
    private var windowsBackRenderer: WindowsRenderer?
    /// What draws what is in front of each view of the platform.
    private var windowsFrontRenderers: [WindowsRenderer] = []
    /// The help texts of the views, with where they are.
    private var windowsHelpTags: [(rect: NSRect, text: String)] = []
    /// The window that shows the help under the pointer, when it has been still long enough.
    private var helpPanel: NSWindow?
    /// The help that waits to be shown.
    private var helpPending: DispatchWorkItem?
    var windowsLastUiaItems: [DisplayListItem]?
    var windowsUiaPending: DispatchWorkItem?
    /// The elements of the views as they were served to UI Automation the last time.
    /// What the view says of its size to the window it is the content of (`SwiftUI.NSHostingView.sizingOptions`).
    public var sizingOptions: NSHostingSizingOptions = .standardBounds {
        didSet { if sizingOptions != oldValue { needsDisplay = true } }
    }
    /// What is done in the window with what the views ask of it, such as a title or the items of a toolbar
    /// (`SwiftUI.NSHostingView.sceneBridgingOptions`). It has to be the content of the window.
    public var sceneBridgingOptions: NSHostingSceneBridgingOptions = [] {
        didSet { if sceneBridgingOptions != oldValue { needsDisplay = true } }
    }
    /// The safe areas the views are kept out of (`SwiftUI.NSHostingView.safeAreaRegions`).
    public var safeAreaRegions: SafeAreaRegions = .all {
        didSet { if safeAreaRegions != oldValue { needsDisplay = true } }
    }
    /// The title and the toolbar items of the window, when this view is its content.
    private var windowsToolbar: _WindowsToolbarController?
    /// Told of the size the content takes when it is offered none.
    var onIdealSize: ((NSSize) -> Void)?
    /// How the window of a scene follows the size of what it shows.
    var resizability: WindowResizability? {
        didSet {
            guard resizability != oldValue else { return }
            windowsSizedEngine = nil
            updateWindowsSizes()
        }
    }
    private weak var windowsSizedEngine: LayoutEngineBox?
    private var windowsIdealSize: NSSize?
    private var appliedWindowBehaviors = WindowBehaviors()
    /// Whether the content was put under the title bar, for a split view or a hidden title bar.
    private var appliedSplitWindowChrome = false

    /// Turns off the buttons of the window its views do not want, as on the Mac.
    private func updateWindowBehaviors(_ window: NSWindow, to wanted: WindowBehaviors) {
        guard wanted != appliedWindowBehaviors else { return }
        func set(_ mask: NSWindow.StyleMask, _ behavior: WindowInteractionBehavior?, _ last: WindowInteractionBehavior?) {
            guard behavior != last else { return }
            if behavior == .disabled { window.styleMask.remove(mask) } else { window.styleMask.insert(mask) }
        }
        set(.closable, wanted.dismiss, appliedWindowBehaviors.dismiss)
        set(.miniaturizable, wanted.minimize, appliedWindowBehaviors.minimize)
        set(.resizable, wanted.resize, appliedWindowBehaviors.resize)
        if wanted.fullScreen != appliedWindowBehaviors.fullScreen {
            window.collectionBehavior.remove([.fullScreenPrimary, .fullScreenNone])
            if let behavior = wanted.fullScreen, behavior != .automatic {
                window.collectionBehavior.insert(behavior == .disabled ? .fullScreenNone : .fullScreenPrimary)
            }
        }
        appliedWindowBehaviors = wanted
    }
    /// Where the last frame was drawn again.
    var paintedAreas: [RenderRect] { windowsRenderer.paintedAreas }

    /// Tells `onIdealSize` when the hosted content's ideal size changes, and updates window min/max sizes if needed.
    private func updateWindowsSizes() {
        guard onIdealSize != nil || resizability != nil,
              let host = graphHost,
              let weakLayout = currentLayoutOutput,
              let computer: LayoutComputer = host.readWeakRootOutput(weakLayout),
              computer.engine !== windowsSizedEngine else { return }
        windowsSizedEngine = computer.engine
        if onIdealSize != nil {
            let measured = computer.engine.size(.unspecified)
            let ideal = NSSize(width: measured.width.rounded(.up), height: measured.height.rounded(.up))
            if ideal != windowsIdealSize {
                windowsIdealSize = ideal
                onIdealSize?(ideal)
            }
        }
        if let resizability, resizability != .automatic, let window, window.contentView === self {
            let least = computer.engine.size(.zero)
            window.minSize = NSSize(width: least.width.rounded(.up), height: least.height.rounded(.up))
            if resizability == .contentSize {
                let most = computer.engine.size(.infinity)
                window.maxSize = NSSize(width: most.width.isFinite ? most.width.rounded(.up) : .greatestFiniteMagnitude,
                                        height: most.height.isFinite ? most.height.rounded(.up) : .greatestFiniteMagnitude)
            }
        }
    }

    /// What the views use of the system, which on the Mac comes from AppKit.
    private func setupForWindows(_ host: GraphHost) {
        _setHeldModifiers { EventModifiers(NSEvent.modifierFlags) }
        // The graph is shared by every hosting view: what it says of the system goes in when no evaluation is running,
        // and when this view is made while another one evaluates, when it is over.
        // El motor pide el drag de OLE cuando una vista lo comienza, y el OLE de otros llega por el drop target.
        host.beginDrag = { [weak self] session in
            MainActor.assumeIsolated { self?.carryWindowsDrag(session) ?? false }
        }
        if Graph.isUpdating {
            nonisolated(unsafe) let (host, view) = (host, self)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    host.data.environment.value.textMeasurer = SystemTextMeasurer()
                    host.data.environment.value.imageProvider = WindowsImageProvider()
                    host.data.environment.value._systemPopoverHost = _SystemPopoverHost(view: view)
                    host.data.environment.value.colorScheme = NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
                    host.data.environment.value._scrollIndicatorThickness = 8
                    host.data.environment.value._scrollerGutter = 15
                    host.data.environment.value._optionMenuPresenter = { [weak view] titles, selected, anchor, choose in
                        nonisolated(unsafe) let open = { view?.openMenu(titles, selected: selected, anchor: anchor, choose: choose) }
                        DispatchQueue.main.async { MainActor.assumeIsolated { open() } }
                    }
                    host.data.environment.value._actionMenuPresenter = { [weak view] entries in
                        nonisolated(unsafe) let open = { view?.openMenu(entries) }
                        DispatchQueue.main.async { MainActor.assumeIsolated { open() } }
                    }
                    view.renderPassFresh = false
                    view.windowsSizedEngine = nil
                    view.renderPass()
                    view.needsDisplay = true
                }
            }
        } else {
            host.data.environment.value.textMeasurer = SystemTextMeasurer()
            host.data.environment.value.imageProvider = WindowsImageProvider()
            host.data.environment.value._systemPopoverHost = _SystemPopoverHost(view: self)
            host.data.environment.value.colorScheme = NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
            host.data.environment.value._scrollIndicatorThickness = 8
            host.data.environment.value._scrollerGutter = 15
            host.data.environment.value._optionMenuPresenter = { [weak self] titles, selected, anchor, choose in
                nonisolated(unsafe) let open = { self?.openMenu(titles, selected: selected, anchor: anchor, choose: choose) }
                DispatchQueue.main.async { MainActor.assumeIsolated { open() } }
            }
            host.data.environment.value._actionMenuPresenter = { [weak self] entries in
                nonisolated(unsafe) let open = { self?.openMenu(entries) }
                DispatchQueue.main.async { MainActor.assumeIsolated { open() } }
            }
        }
    }

    private var lastWindowsHelpTagsItems: [DisplayListItem]?

    /// Puts the tooltips of the views up to date, as the Mac does with its tooltips of AppKit.
    private func updateWindowsHelpTags() {
        if let last = lastWindowsHelpTagsItems, Self.sameBuffer(last, presentedItems) { return }
        lastWindowsHelpTagsItems = presentedItems
        let tags = (graphHost?.helpTags() ?? []).map {
            (rect: NSRect(x: $0.rect.origin.x, y: $0.rect.origin.y, width: $0.rect.width, height: $0.rect.height),
             text: $0.text)
        }
        guard !tags.elementsEqual(windowsHelpTags, by: { $0.rect == $1.rect && $0.text == $1.text }) else { return }
        hideHelp()
        windowsHelpTags = tags
    }

    /// Takes the help that waits, and the one that shows.
    private func hideHelp() {
        helpPending?.cancel()
        helpPending = nil
        if let helpPanel {
            helpPanel.parent?.removeChildWindow(helpPanel)
            helpPanel.orderOut(nil)
        }
        helpPanel = nil
    }

    /// Shows the help of the point of the pointer, after a pause, while the pointer stays there.
    private func help(at point: NSPoint) {
        let tag = windowsHelpTags.first { $0.rect.contains(point) }
        if let tag {
            if helpPending != nil { return }
            hideHelp()
            nonisolated(unsafe) let (text, point) = (tag.text, point)
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated {
                    guard let view = self, let window = view.window else { return }
                    let isDark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                    let tipBg = isDark ? Color(white: 0.17) : Color(white: 0.97)
                    let tipFg = isDark ? Color(white: 0.92) : Color(white: 0.1)
                    let tipBorder = isDark ? Color(white: 1, opacity: 0.18) : Color(white: 0, opacity: 0.14)
                    let hosting = NSHostingView<AnyView>(unsized: AnyView(Text(verbatim: text)
                        .font(.system(size: 11))
                        .foregroundColor(tipFg)
                        .padding(EdgeInsets(top: 3, leading: 7, bottom: 4, trailing: 7))
                        .background(tipBg)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(tipBorder, lineWidth: 1))
                        .cornerRadius(4)))
                    let ideal = hosting.calculateFittingSize(proposal: .unspecified)
                    let size = ideal.width <= 280
                        ? ideal
                        : hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 280, height: nil))
                    let w = max(24.0, size.width.rounded(.up)), h = max(18.0, size.height.rounded(.up))
                    let at = window.convertPoint(toScreen: NSPoint(x: view.frame.origin.x + point.x + 12,
                                                                    y: view.frame.origin.y + point.y + 18))
                    let rect = NSRect(x: at.x.rounded(), y: at.y.rounded(), width: w, height: h)
                    let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                                        backing: .buffered, defer: false)
                    panel.appearance = window.appearance
                    panel.contentView = hosting
                    panel.setFrame(rect, display: true)
                    window.addChildWindow(panel, ordered: .above)
                    view.helpPanel = panel
                }
            }
            helpPending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
        } else if helpPanel != nil || helpPending != nil {
            hideHelp()
        }
    }

    // MARK: Drags, as AppKit gives them to a destination

    open override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { windowsDragOperation(sender) }

    open override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { windowsDragOperation(sender) }

    open override func draggingExited(_ sender: (any NSDraggingInfo)?) { sendWindowsDrag(.exited) }

    open override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        sendWindowsDrag(windowsDragEvent(sender, dropped: true))
    }

    open override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            _ = updateWindowAppearance()
            registerWindowsDropTarget()
            layout()
        } else {
            hideHelp()
            registerWindowsDropTarget()
        }
    }

    open override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if updateWindowAppearance() {
            renderPass()
            needsDisplay = true
        }
    }

    private var setsWindowAppearance = false

    /// Gives the window the look its views ask for, and them the one it has. Returns whether they have to be drawn again.
    /// The views that are not the content, such as the items of the toolbar, only take the look of the window.
    private func updateWindowAppearance() -> Bool {
        guard let window, let host = graphHost else { return false }
        if window.contentView === self {
            let wanted = (host.readRootPreference(PreferredColorSchemeKey.self) ?? nil).flatMap { NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) }
            if wanted != nil || setsWindowAppearance {
                setsWindowAppearance = wanted != nil
                if window.appearance != wanted { window.appearance = wanted }
            }
        }
        let scheme: ColorScheme = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
        guard host.data.environment.value.colorScheme != scheme else { return false }
        host.data.environment.value.colorScheme = scheme
        return true
    }

    open override func layout() {
        renderPass()
    }

    open override var fittingSize: NSSize {
        let size = calculateFittingSize(proposal: ProposedLayoutSize(width: frame.size.width, height: nil))
        return NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
    }

    open override func mouseDown(with event: NSEvent) {
        if forwardToPlatformView(event) { return }
        super.mouseDown(with: event)
        handlePointerEvent(event)
    }

    open override func mouseUp(with event: NSEvent) {
        if forwardToPlatformView(event) { return }
        super.mouseUp(with: event)
        handlePointerEvent(event)
    }

    open override func mouseDragged(with event: NSEvent) {
        if forwardToPlatformView(event) { return }
        super.mouseDragged(with: event)
        let pointerHandled = handlePointerEvent(event, deferRender: true)
        let hoverHandled = hover(at: event, deferRender: true)
        if pointerHandled || hoverHandled, !hasQueuedDragEvent() {
            renderPass()
            needsDisplay = true
        }
    }

    open override func mouseMoved(with event: NSEvent) {
        if forwardToPlatformView(event) { return }
        hover(at: event)
    }
    open override func mouseExited(with event: NSEvent) {
        hideHelp()
        hover(at: nil)
    }

    /// Gives the event to the hosted view that the views point at, and says whether it took it.
    private func forwardToPlatformView(_ event: NSEvent) -> Bool {
        guard !platformViews.isEmpty else { return false }
        let place = LayoutPoint(x: event.locationInWindow.x, y: event.locationInWindow.y)
        guard let found = graphHost?.platformView(at: place) as? _WindowsHostedHandle,
              let view = found.platformView, let frame = platformViews.frameOf(view) else { return false }
        let local = NSPoint(x: event.locationInWindow.x - frame.origin.x, y: event.locationInWindow.y - frame.origin.y)
        let localEvent = NSEvent(type: event.type, location: local, modifierFlags: event.modifierFlags,
                                 timestamp: event.timestamp, windowNumber: event.windowNumber,
                                 characters: event.characters, charactersIgnoringModifiers: event.charactersIgnoringModifiers,
                                 keyCode: event.keyCode,
                                 deltaX: event.deltaX, deltaY: event.deltaY, clickCount: event.clickCount)
        switch event.type {
        case .leftMouseDown: view.mouseDown(with: localEvent)
        case .leftMouseUp: view.mouseUp(with: localEvent)
        case .leftMouseDragged: view.mouseDragged(with: localEvent)
        case .mouseMoved: view.mouseMoved(with: localEvent)
        default: return false
        }
        needsDisplay = true
        return true
    }

    /// Tells the views where the pointer is, or with `nil` that it has left.
    @discardableResult
    private func hover(at event: NSEvent?, deferRender: Bool = false) -> Bool {
        let point = event.map { pointerPoint($0) }
        if presentedItems.isEmpty { renderPass() }
        let handled = graphHost?.send(hoverAt: point) == true
        if handled && !deferRender {
            renderPass()
            needsDisplay = true
        }
        // A hosted view under the pointer says its own cursor, and draws its own hover.
        if let point, !platformViews.isEmpty, let found = graphHost?.platformView(at: point) as? _WindowsHostedHandle,
           let view = found.platformView, let frame = platformViews.frameOf(view) {
            let local = LayoutPoint(x: point.x - frame.origin.x, y: point.y - frame.origin.y)
            switch view.cursorStyle(at: NSPoint(x: local.x, y: local.y)) {
            case .arrow: NSCursor.arrow.set()
            case .iBeam: NSCursor.iBeam.set()
            case .pointingHand: NSCursor.pointingHand.set()
            case .resizeLeftRight: NSCursor.resizeLeftRight.set()
            case .resizeUpDown: NSCursor.resizeUpDown.set()
            case .openHand: NSCursor.openHand.set()
            case .closedHand: NSCursor.closedHand.set()
            case .crosshair: NSCursor.crosshair.set()
            }
            return handled
        }
        if let point {
            help(at: NSPoint(x: point.x, y: point.y))
        } else {
            hideHelp()
        }
        switch point.flatMap({ graphHost?.cursor(at: $0) }) ?? .arrow {
        case let .image(pointer): (pointer.cursor as? AtomicKit.NSCursor ?? .arrow).set()
        case .iBeam, .verticalIBeam: NSCursor.iBeam.set()
        case .pointingHand: NSCursor.pointingHand.set()
        case .resizeLeftRight, .resizeLeft, .resizeRight: NSCursor.resizeLeftRight.set()
        case .resizeUpDown, .resizeUp, .resizeDown: NSCursor.resizeUpDown.set()
        case .openHand: NSCursor.openHand.set()
        case .closedHand: NSCursor.closedHand.set()
        case .crosshair: NSCursor.crosshair.set()
        default: NSCursor.arrow.set()
        }
        return handled
    }

    open override func rightMouseDown(with event: NSEvent) {
        renderPass()
        guard let click = graphHost?.secondaryClick(at: pointerPoint(event)) else { return }
        let point = event.locationInWindow
        switch click {
        case .menu(let entries): openMenu(entries, at: point)
        case .textInput:
            openMenu(contextEditingEntries(), at: point)
        }
    }

    open override func scrollWheel(with event: NSEvent) {
        if presentedItems.isEmpty { renderPass() }
        // Match macOS line-scroll step (1 line per wheel notch, scaled by each scrollable's wheelLine).
        let step = _ScrollSettings.wheelLine
        guard graphHost?.send(scrollAt: LayoutPoint(x: event.locationInWindow.x, y: event.locationInWindow.y), deltaX: event.deltaX * step,
                              deltaY: event.deltaY * step, phase: .lines, time: animationClock()) == true else { return }
        renderPass()
        needsDisplay = true
    }

    // MARK: Menus

    private func openMenu(_ entries: [_MenuEntry], at point: NSPoint? = nil) {
        guard let window else { return }
        let resolved: NSPoint
        if let point {
            resolved = NSPoint(x: frame.origin.x + point.x, y: frame.origin.y + point.y)
        } else {
            let localCursor = NSPoint(x: pressedPlace.x - frame.origin.x, y: pressedPlace.y - frame.origin.y)
            let anchor = presentedItems.last { item in
                let inside = localCursor.x >= item.frame.x && localCursor.x <= item.frame.x + item.size.width
                    && localCursor.y >= item.frame.y && localCursor.y <= item.frame.y + item.size.height
                guard inside else { return false }
                if case let .control(ctrl)? = item.content {
                    return ctrl.kind == .pullDownButton || ctrl.kind == .popupButton || ctrl.kind == .pushButton
                }
                return false
            } ?? presentedItems.last { item in
                let inside = localCursor.x >= item.frame.x && localCursor.x <= item.frame.x + item.size.width
                    && localCursor.y >= item.frame.y && localCursor.y <= item.frame.y + item.size.height
                guard inside else { return false }
                if case let .hitRegion(region)? = item.content { return region.kind == .press }
                return false
            }
            if let anchor {
                let splitPrimary = presentedItems.last { item in
                    guard case let .hitRegion(region)? = item.content, region.kind == .press else { return false }
                    let sameRow = abs(item.frame.y - anchor.frame.y) <= 4 && abs(item.size.height - anchor.size.height) <= 8
                    let rightEdge = item.frame.x + item.size.width
                    return sameRow
                        && item.frame.x >= anchor.frame.x - 4
                        && rightEdge < anchor.frame.x + anchor.size.width - 4
                        && localCursor.x >= rightEdge - 1
                        && localCursor.y >= item.frame.y && localCursor.y <= item.frame.y + item.size.height
                }
                let anchorX = splitPrimary.map { $0.frame.x + $0.size.width } ?? anchor.frame.x
                resolved = NSPoint(x: frame.origin.x + anchorX, y: frame.origin.y + anchor.frame.y + anchor.size.height + 2)
            } else {
                resolved = pressedPlace
            }
        }
        NSMenu(items: windowsMenuItems(for: entries)).popUp(positioning: nil, at: convert(resolved, from: nil), in: self)
        renderPass()
        needsDisplay = true
    }

    private func openMenu(_ titles: [String], selected: Int?, anchor: _OptionMenuAnchor, choose: @escaping (Int) -> Void) {
        guard window != nil else { return }
        let menu = NSMenu(items: titles.enumerated().map { index, title in
            let item = NSMenuItem(title: title, action: { choose(index) })
            if index == selected { item.state = .on }
            return item
        })
        let control = presentedItems.first {
            if case let .hitRegion(region)? = $0.content { return region.id == anchor.region && region.kind == .press }
            return false
        }
        // The option chosen opens over the title of the control.
        let place = control.map { NSPoint(x: frame.origin.x + $0.frame.x - 16, y: frame.origin.y + $0.frame.y + ($0.size.height - (anchor.fontSize * 1.7).rounded()) / 2) }
        menu.minimumWidth = (control?.size.width ?? 0) + 16
        menu.font = .systemFont(ofSize: anchor.fontSize)
        let positioning = menu.items.indices.contains(selected ?? 0) ? menu.items[selected ?? 0] : nil
        menu.popUp(positioning: positioning, at: convert(place ?? pressedPlace, from: nil), in: self)
        renderPass()
        needsDisplay = true
    }

    /// Where the last press was, in the window.
    private var pressedPlace: NSPoint { NSPoint(x: frame.origin.x + lastPress.x, y: frame.origin.y + lastPress.y) }
    private var lastPress = LayoutPoint.zero

    // MARK: Keyboard

    private var canEditText: Bool { graphHost?.canEditFocusedText ?? false }

    @discardableResult
    private func copy() -> Bool {
        guard let selected = graphHost?.selectedText() else { return false }
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(selected, forType: .string)
    }
    private func cut() {
        guard canEditText, graphHost?.selectedText() != nil else { return }
        if copy() {
            sendTextInput(.deleteBackward)
        }
    }
    private func paste() {
        if canEditText, let string = NSPasteboard.general.string(forType: .string) { sendTextInput(.paste(string)) }
    }

    open override func keyDown(with event: NSEvent) {
        renderPass()
        defer { needsDisplay = true }
        guard let host = graphHost else { return }
        if let input = event.input(event.isARepeat ? .repeat : .down) {
            let held = input.modifiers
            if held == .command || held == [.command, .shift], host.hasKeyboardFocus {
                switch input.key {
                case "z": sendTextInput(held == .command ? .undo : .redo); return
                case "y" where held == .command: sendTextInput(.redo); return
                case "a" where held == .command: sendTextInput(.selectAll); return
                case "c" where held == .command: copy(); return
                case "x" where held == .command: cut(); return
                case "v" where held == .command: paste(); return
                default: break
                }
            }
            // The views around the one with the keyboard hear the key first.
            let isSpecial = !held.intersection([.command, .option, .control]).isEmpty || ["\r", "\u{1B}"].contains(input.key)
            if host.send(key: input) || isSpecial && host.perform(_KeyShortcut(input.key, modifiers: held)) {
                renderPass()
                return
            }
            #if os(Windows)
            // The commands of the app take the keys that the views leave, through the menu of the app.
            if NSApplication.shared.mainMenu?.performKeyEquivalent(with: event) == true {
                renderPass()
                return
            }
            #endif
        }
        if let edit = event.edit { sendTextInput(edit) }
    }

    open override func keyUp(with event: NSEvent) {
        guard let input = event.input(.up), graphHost?.send(key: input) == true else { return }
        renderPass()
        needsDisplay = true
    }
    #endif

    /// Sends a pointer event to the views under it and draws what their actions changed.
    @discardableResult
    private func handlePointerEvent(_ event: NSEvent, deferRender: Bool = false) -> Bool {
        #if os(macOS)
        let location = convert(event.locationInWindow, from: nil)
        #elseif os(Windows)
        let location = event.locationInWindow
        #endif
        let point = LayoutPoint(x: location.x, y: location.y)
        #if os(macOS)
        let previous = PointerModifiers.current
        PointerModifiers.current = modifiers(of: event)
        defer { PointerModifiers.current = previous }
        #elseif os(Windows)
        let previous = PointerModifiers.current
        PointerModifiers.current = event.heldModifiers
        defer { PointerModifiers.current = previous }
        if event.type == .leftMouseDown { lastPress = point }
        #endif
        let pointerEvent: PointerEvent
        switch event.type {
        case .leftMouseDown:
            #if os(macOS)
            pressEvent = event
            #endif
            pointerEvent = .down(point, time: event.timestamp)
        case .mouseMoved, .leftMouseDragged:
            pointerEvent = .move(point, time: event.timestamp)
        case .leftMouseUp:
            pointerEvent = .up(point, time: event.timestamp)
        default:
            return false
        }

        if presentedItems.isEmpty { renderPass() }
        let handled = graphHost?.send(pointerEvent) == true
        // A control that follows the pointer by itself takes a release that already waits before the views change.
        if handled, event.type == .leftMouseDown, graphHost?.isTrackingPointer == true, hasQueued(.leftMouseUp) {
            needsDisplay = true
            scheduleLongPress()
            return handled
        }
        if handled && !deferRender {
            renderPass()
            needsDisplay = true
        }
        scheduleLongPress()
        return handled
    }

    /// Performs the synchronous graph rendering and layout update pass.
    func renderPass() {
        guard !_PendingHostingRedraws.isActive(redrawOrder) else {
            scheduleRedraw()
            return
        }
        _PendingHostingRedraws.begin(redrawOrder)
        defer { _PendingHostingRedraws.end(redrawOrder) }
        graphHost?.setViewportSize(LayoutSize(width: frame.size.width, height: frame.size.height))
        #if os(macOS)
        graphHost?.setRootOrigin(originInWindow)
        if let host = graphHost, host.safeArea != windowSafeArea {
            host.setSafeArea(windowSafeArea)
            sizedEngine = nil
        }
        #endif
        guard let renderer = rendererHost else { return }
        graphHost?.advanceMotions(at: frameClock())
        graphHost?.wakeViews(shownAt: frameDate ?? Date())
        if let host = graphHost, host.drawHiddenViewsBeforeAnimating(at: Time(seconds: 0)),
           let list = currentDisplayListOutput.flatMap({ host.readWeakRootOutput($0) }) {
            _ = animator.items(for: list.items, transaction: Transaction(), at: frameClock())
        }
        renderer.render(at: Time(seconds: 0)) { h in
            h.instantiateIfNeeded()
        }
        // Lifecycle actions and focus requests change what is drawn, which may call for more of them. A view that
        // never settles is left for the next redraw.
        var focusMoved = false
        for _ in 0..<8 {
            guard let host = graphHost else { break }
            #if os(macOS)
            let ran = !hasLeft && host.processLifecycle()
            #else
            let ran = host.processLifecycle()
            #endif
            let moved = host.reconcileFocus()
            focusMoved = focusMoved || moved
            let hovered = host.reconcileHover()
            #if os(macOS)
            let pressed = host.advanceLongPress(at: animationClock())
            #elseif os(Windows)
            let pressed = host.advanceLongPress(at: animationClock())
            #else
            let pressed = false
            #endif
            // A preference that changed while it was drawn may have changed a state: the toolbar is read after that.
            guard ran || moved || hovered || pressed || host.hasPendingViewportUpdate || host.hasPendingTransactions
            else { break }
            _PendingHostingRedraws.flushEarlier(before: redrawOrder)
            renderer.render(at: Time(seconds: 0)) { _ in }
        }
        #if os(macOS)
        // The scheme a view asks of the window changes what all the views draw.
        if updateWindowAppearance() { renderer.render(at: Time(seconds: 0)) { _ in } }
        #elseif os(Windows)
        if updateWindowAppearance() { renderer.render(at: Time(seconds: 0)) { _ in } }
        #endif
        advanceAnimations()
        #if os(macOS)
        if focusMoved { takeKeyboard() }
        scheduleLongPress()
        let splitChromeChanged = updateWindowSplitChrome()
        updateWindowToolbar()
        if splitChromeChanged || updateWindowTitlebarHeight() { renderer.render(at: Time(seconds: 0)) { _ in } }
        if !isDraggingPointer {
            updateHelpTags()
            updateDropTypes()
        }
        updateSizes()
        renderPassFresh = !animator.isAnimating && graphHost?.isMoving != true
        #elseif os(Windows)
        scheduleLongPress()
        updateWindowsSizes()
        updateWindowsHelpTags()
        pushWindowsAccessibilityTree()
        if let window, window.contentView === self {
            let splitChrome = graphHost?.readRootPreference(_SplitViewWindowChromeKey.self).flatMap { $0 }
            let isSplit = splitChrome != nil
            let hidesTitleBar = graphHost?.readRootPreference(_WindowTitleBarHiddenPreferenceKey.self) ?? false
            let overContent = isSplit || hidesTitleBar
            // The content goes under the title bar as on the Mac: a full size content view under a transparent bar.
            if overContent {
                if !window.styleMask.contains(.fullSizeContentView) { window.styleMask.insert(.fullSizeContentView) }
                if !window.titlebarAppearsTransparent { window.titlebarAppearsTransparent = true }
                if hidesTitleBar, window.titleVisibility != .hidden { window.titleVisibility = .hidden }
                appliedSplitWindowChrome = true
            } else if appliedSplitWindowChrome {
                window.styleMask.remove(.fullSizeContentView)
                window.titlebarAppearsTransparent = false
                appliedSplitWindowChrome = false
            }
            // Behind the sidebar, what is behind the window shows through, as on the Mac: a visual effect view that
            // blends with what is behind the window, at the back of the views.
            let backdropWidth = (splitChrome?.usesTranslucentSidebar == true) ? (splitChrome?.sidebarWidth ?? 0) : 0
            if backdropWidth > 0 {
                let backdrop = windowsSidebarBackdrop ?? {
                    let made = _WindowsSidebarBackdrop(frame: .zero)
                    made.material = .sidebar
                    made.blendingMode = .behindWindow
                    made.state = .followsWindowActiveState
                    subviews.insert(made, at: 0)
                    windowsSidebarBackdrop = made
                    return made
                }()
                let place = NSRect(x: 0, y: 0, width: backdropWidth, height: bounds.size.height)
                if backdrop.frame != place { backdrop.frame = place }
            } else if let backdrop = windowsSidebarBackdrop {
                backdrop.removeFromSuperview()
                windowsSidebarBackdrop = nil
            }
            if let host = graphHost {
                let behaviors = host.readRootPreference(WindowBehaviorsKey.self) ?? WindowBehaviors()
                updateWindowBehaviors(window, to: behaviors)
                let sizeBeforeToolbar = frame.size
                let toolbar = windowsToolbar ?? _WindowsToolbarController()
                windowsToolbar = toolbar
                toolbar.update(window, from: host)
                // Keep NavigationSplitView's titlebar height synced with the active toolbarStyle (52 / 38 / 64),
                // and sync native Windows 11 Acrylic sidebar backdrop state.
                var needsRerender = false
                if frame.size != sizeBeforeToolbar {
                    updateWindowsSizes()
                    needsRerender = true
                }
                // The system shows what is behind the window unless the person asked for less transparency.
                let usesBackdrop = windowsSidebarBackdrop != nil && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
                if host.data.environment.value._usesNativeSidebarBackdrop != usesBackdrop {
                    host.data.environment.value._usesNativeSidebarBackdrop = usesBackdrop
                    needsRerender = true
                }
                if overContent {
                    // What the title bar and the toolbar cover, as on the Mac.
                    let inset = max(0, bounds.size.height - window.contentLayoutRect.size.height)
                    let resolved = inset > 0 ? inset : 28
                    if abs(host.data.environment.value._sceneTitlebarHeight - resolved) > 0.5 {
                        host.data.environment.value._sceneTitlebarHeight = resolved
                        needsRerender = true
                    }
                }
                if needsRerender { renderer.render(at: Time(seconds: 0)) { _ in } }
            }
        }
        renderPassFresh = !animator.isAnimating && graphHost?.isMoving != true
        #endif
        // What asked for another redraw along the way, such as rows to be made, is in this one.
        if redrawScheduled, graphHost?.hasPendingTransactions == false {
            redrawScheduled = false
            if !isDrawing { needsDisplay = true }
        }
    }

    #if os(macOS)
    /// The items the view asks its window's toolbar to show.
    var toolbarEntries: [_ToolbarEntry] {
        graphHost?.readRootPreference(ToolbarItemsKey.self) ?? []
    }

    /// The window, for the actions of the environment.
    private let windowReference = _WindowReference()
    private var appliedBehaviors = WindowBehaviors()

    /// Turns off the buttons of the window its views do not want.
    private func updateWindowBehaviors(_ window: AppKit.NSWindow) {
        let wanted = graphHost?.readRootPreference(WindowBehaviorsKey.self) ?? WindowBehaviors()
        guard wanted != appliedBehaviors else { return }
        func set(_ mask: AppKit.NSWindow.StyleMask, _ behavior: WindowInteractionBehavior?, _ last: WindowInteractionBehavior?) {
            guard behavior != last else { return }
            if behavior == .disabled { window.styleMask.remove(mask) } else { window.styleMask.insert(mask) }
        }
        set(.closable, wanted.dismiss, appliedBehaviors.dismiss)
        set(.miniaturizable, wanted.minimize, appliedBehaviors.minimize)
        set(.resizable, wanted.resize, appliedBehaviors.resize)
        if wanted.fullScreen != appliedBehaviors.fullScreen {
            window.collectionBehavior.remove([.fullScreenPrimary, .fullScreenNone])
            if let behavior = wanted.fullScreen, behavior != .automatic {
                window.collectionBehavior.insert(behavior == .disabled ? .fullScreenNone : .fullScreenPrimary)
            }
        }
        appliedBehaviors = wanted
    }

    /// Whether every click is for the views, as in a panel that never takes the keyboard.
    var answersFirstMouse = false

    open override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        if answersFirstMouse { return true }
        guard let event else { return false }
        let location = convert(event.locationInWindow, from: nil)
        return graphHost?.allowsWindowActivation(at: LayoutPoint(x: location.x, y: location.y)) ?? false
    }

    override func commandAction(for selector: Selector) -> (() -> Void)? {
        graphHost?.readRootPreference(CommandActionsKey.self)?.actions[selector]
    }

    private var toolbarController: _WindowToolbarController?
    private var appliedSplitWindowChrome = false
    private var appliedToolbarSettings = ToolbarSettings()
    private var titlebarBackground: NSView?
    private var sidebarBackdropView: AppKit.NSVisualEffectView?
    private var appliedTitle: (title: String, subtitle: String, document: URL?) = ("", "", nil)
    /// The title the window has while no view gives it one.
    private var titleOfScene = ""

    /// Gives the window the title, the second line and the file its views ask for.
    private func updateWindowTitle(_ window: AppKit.NSWindow) {
        guard let host = graphHost else { return }
        let title = host.readRootPreference(NavigationTitleKey.self) ?? ""
        let subtitle = host.readRootPreference(NavigationSubtitleKey.self) ?? ""
        let document = host.readRootPreference(NavigationDocumentKey.self) ?? nil
        guard title != appliedTitle.title || subtitle != appliedTitle.subtitle || document != appliedTitle.document else { return }
        if appliedTitle.title.isEmpty { titleOfScene = window.title }
        window.title = title.isEmpty ? titleOfScene : title
        window.subtitle = subtitle
        if document != appliedTitle.document { window.representedURL = document }
        appliedTitle = (title, subtitle, document)
    }

    /// Syncs the hosting window's actual titlebar/toolbar height (`bounds.height - contentLayoutRect.height`)
    /// into the environment so scene-root `NavigationSplitView` adapts to `.unified`, `.unifiedCompact`,
    /// `.expanded`, or toolbar-less titlebars automatically.
    @discardableResult
    private func updateWindowTitlebarHeight() -> Bool {
        guard let host = graphHost, let window, window.contentView === self else { return false }
        guard window.styleMask.contains(.fullSizeContentView) else { return false }
        let hostingBounds = AtomicGraphics.CGRect(platformValue: bounds)
        let contentBounds = AtomicGraphics.CGRect(platformValue: window.contentLayoutRect)
        let inset = max(0, hostingBounds.height - contentBounds.height)
        let resolved = inset > 0 ? inset : 28
        guard abs(host.data.environment.value._sceneTitlebarHeight - resolved) > 0.5 else { return false }
        host.data.environment.value._sceneTitlebarHeight = resolved
        return true
    }

    /// Switches the hosting window between full-width standard titlebar and full-size split-view titlebar
    /// when a `NavigationSplitView` is at the root of the scene. Embedded split views do not emit this preference.
    private func registerCommands() {
        for selector in graphHost?.readRootPreference(CommandActionsKey.self)?.actions.keys.map({ $0 }) ?? [] {
            Self.addCommand(selector)
        }
        _ServiceTypes.add(services)
    }

    override var services: _Services { graphHost?.readRootPreference(_ServicesKey.self) ?? _Services() }

    @discardableResult
    private func updateWindowSplitChrome() -> Bool {
        guard sceneBridgingOptions.contains(.toolbars), let window, window.contentView === self else { return false }
        let splitChrome = graphHost?.readRootPreference(_SplitViewWindowChromeKey.self).flatMap { $0 }
        let hidesTitleBar = graphHost?.readRootPreference(_WindowTitleBarHiddenPreferenceKey.self) ?? false
        if splitChrome != nil || hidesTitleBar {
            if !window.styleMask.contains(.fullSizeContentView) {
                window.styleMask.insert(.fullSizeContentView)
            }
            window.titlebarAppearsTransparent = true
            if hidesTitleBar {
                window.titleVisibility = .hidden
            }
            if !appliedSplitWindowChrome && window.toolbarStyle == .automatic {
                window.toolbarStyle = .unified
            }
            window.titlebarSeparatorStyle = .none
            appliedSplitWindowChrome = true
        } else if appliedSplitWindowChrome {
            window.styleMask.remove(.fullSizeContentView)
            window.titlebarAppearsTransparent = false
            window.titlebarSeparatorStyle = .automatic
            appliedSplitWindowChrome = false
        }

        // Translucent behind-window vibrancy behind the sidebar column (matches native SwiftUI NavigationSplitView).
        // `zPosition = -2` places it strictly behind `_WindowContentLayer` (`zPosition = -1`) and child subviews (`0`).
        let wantsBackdrop = splitChrome?.usesTranslucentSidebar == true && (splitChrome?.sidebarWidth ?? 0) > 0
        if wantsBackdrop, let width = splitChrome?.sidebarWidth {
            let effectView = sidebarBackdropView ?? {
                let v = _PassiveVisualEffectView(frame: .zero)
                v.material = .sidebar
                v.blendingMode = .behindWindow
                v.state = .followsWindowActiveState
                v.wantsLayer = true
                addSubview(v, positioned: .below, relativeTo: subviews.first)
                v.layer?.zPosition = -2
                sidebarBackdropView = v
                return v
            }()
            if effectView.layer?.zPosition != -2 { effectView.layer?.zPosition = -2 }
            let target = AppKit.NSRect(x: 0, y: 0, width: width, height: bounds.height)
            if effectView.frame != target { effectView.frame = target }
        } else if let existing = sidebarBackdropView {
            existing.removeFromSuperview()
            sidebarBackdropView = nil
        }

        if let host = graphHost, host.data.environment.value._usesNativeSidebarBackdrop != wantsBackdrop {
            host.data.environment.value._usesNativeSidebarBackdrop = wantsBackdrop
            return true
        }
        return false
    }

    /// Paints what is behind the title and the toolbar of the window.
    private func updateTitlebarBackground(_ style: AnyShapeStyle?, in window: AppKit.NSWindow) {
        titlebarBackground?.removeFromSuperview()
        titlebarBackground = nil
        guard let style, let bar = window.standardWindowButton(.closeButton)?.superview else { return }
        let view = NSHostingView<AnyView>(unsized: AnyView(Rectangle().fill(style)))
        view.frame = bar.bounds
        view.autoresizingMask = [.width, .height]
        bar.addSubview(view, positioned: .below, relativeTo: nil)
        titlebarBackground = view
    }

    /// Shows the toolbar items in the window, when this view is the window's content. The views of the toolbar's own
    /// items, and views inside other views, leave the window's toolbar alone.
    private func updateWindowToolbar() {
        guard let window, window.contentView === self else { return }
        if sceneBridgingOptions.contains(.title) { updateWindowTitle(window) }
        updateWindowBehaviors(window)
        registerCommands()
        guard sceneBridgingOptions.contains(.toolbars) else { return }
        let settings = graphHost?.readRootPreference(ToolbarSettingsKey.self) ?? ToolbarSettings()
        if settings != appliedToolbarSettings {
            let background = settings.hidesBackground ? nil : settings.background
            window.titlebarAppearsTransparent = settings.hidesBackground || background != nil || appliedSplitWindowChrome
            updateTitlebarBackground(background, in: window)
            if settings.hidesTitle != appliedToolbarSettings.hidesTitle {
                window.titleVisibility = settings.hidesTitle ? .hidden : .visible
            }
            if settings.role == .editor || settings.role == .browser, window.toolbarStyle == .automatic {
                window.toolbarStyle = settings.role == .editor ? .unifiedCompact : .unified
            }
            _WindowDelegate.of(window, ifNeeded: settings.fullScreen != .automatic)?.hidesToolbarInFullScreen
                = settings.fullScreen == .onHover
            appliedToolbarSettings = settings
        }
        let entries = settings.isHidden ? [] : toolbarEntries
        let split = settings.isHidden ? nil : graphHost?.readRootPreference(_SplitToolbarKey.self).flatMap { $0 }
        if entries.isEmpty, split == nil {
            toolbarController?.detach(from: window)
            toolbarController = nil
            return
        }
        if let old = toolbarController, old.customizationID != settings.customizationID {
            old.detach(from: window)
            toolbarController = nil
        }
        let controller = toolbarController ?? _WindowToolbarController(customizationID: settings.customizationID)
        toolbarController = controller
        controller.update(
            entries,
            windowWidth: AtomicGraphics.CGRect(platformValue: window.frame).width,
            hasFullSizeContentView: window.styleMask.contains(.fullSizeContentView),
            pushesToTheEnd: split != nil && (settings.hidesTitle || window.titleVisibility == .hidden),
            colorScheme: settings.colorScheme,
            accessoryBars: settings.accessoryBars,
            split: split,
            hasSidebarToggle: !settings.hidesSidebarToggle,
            in: self,
            attachTarget: window
        )
    }
    #endif

    open override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        #if os(macOS)
        let layoutIsPending = needsLayout
        #else
        let layoutIsPending = false
        #endif
        if !renderPassFresh || layoutIsPending || presentedItems.isEmpty {
            isDrawing = true
            renderPass()
            isDrawing = false
        }
        renderPassFresh = false
        #if os(macOS)
        if !drawInWindowLayer() { render(DisplayList(items: backItems)) }
        #elseif os(Windows)
        drawForWindows(dirtyRect)
        #endif
    }

    #if os(macOS)
    private var windowLayer: _WindowContentLayer?
    /// What draws the content with Skia on the GPU, when windows draw so.
    private var skiaRenderer: SkiaLayerRenderer?
    private var transformSession: _TransformedGroupSession?
    private var transformSettleTimer: Foundation.Timer?
    /// Where the last frame was drawn again in the layer of the window.
    private(set) var paintedAreas: [RenderRect] = []

    private func teardownTransformSession() {
        transformSettleTimer?.invalidate()
        transformSettleTimer = nil
        transformSession?.removeFromSuperlayer()
        transformSession = nil
    }

    private func scheduleTransformSettle() {
        transformSettleTimer?.invalidate()
        let timer = Foundation.Timer(timeInterval: 0.15, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.transformSession != nil else { return }
                self.teardownTransformSession()
                self.windowLayer?.shown = nil
                self.needsDisplay = true
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        transformSettleTimer = timer
    }

    /// Has the next frame drawn whole: the same things look different.
    private func drawAllAgain() {
        NativeMacRenderer.forgetDrawings()
        skiaRenderer?.drawAllAgain()
        teardownTransformSession()
        guard let windowLayer else { return }
        windowLayer.shown = nil
        needsDisplay = true
    }

    /// Draws the content of a window in a layer of its own, when it goes to the screen. Returns whether it did.
    private func drawInWindowLayer() -> Bool {
        guard let window, window.contentView === self, let layer, let frameView = superview else {
            teardownTransformSession()
            windowLayer?.removeFromSuperlayer()
            windowLayer = nil
            return false
        }
        // A picture of the view or a page to print is drawn where it was asked for.
        guard let context = NSGraphicsContext.current, context.isDrawingToScreen, context.cgContext.data == nil else {
            teardownTransformSession()
            windowLayer?.isInPicture = true
            return false
        }
        let content = windowLayer ?? _WindowContentLayer()
        content.isInPicture = false
        if content.superlayer !== layer {
            layer.insertSublayer(content, at: 0)
            windowLayer = content
            content.shown = nil
        }
        // What is drawn above the view shows through the title bar.
        let area = convert(frameView.bounds, from: frameView)
        let frame = convertToLayer(area), scale = window.backingScaleFactor
        if content.frame != frame || content.contentsScale != scale {
            teardownTransformSession()
            content.frame = frame
            content.contentsScale = scale
            content.shown = nil
        }
        let range = graphHost?.data.environment.value.allowedDynamicRange
        let wantsEDR = range == .high || range == .constrainedHigh
        if content.wantsExtendedDynamicRangeContent != wantsEDR {
            content.wantsExtendedDynamicRangeContent = wantsEDR
        }
        let origin = RenderPoint(x: area.minX, y: area.minY)
        guard let list = renderList(of: backItems) else {
            teardownTransformSession()
            content.shown = nil
            skiaRenderer?.render(RenderDisplayList(commands: []), origin: origin, frame: frame, scale: scale,
                                 wideColor: window.canRepresent(.p3))
            return true
        }
        // With Skia the GPU draws the content, and CoreGraphics only what Skia does not draw yet, apart.
        if SkiaLayerRenderer.isEnabled, let skia = skiaRenderer ?? SkiaLayerRenderer.make(drawingApart: { [unowned self] in
            NativeMacRenderer(imageResolver: Self.image, shadowOffsetYSign: -1, effectColorSpace: self.window?.colorSpace?.cgColorSpace)
        }) {
            skiaRenderer = skia
            if skia.layer.superlayer !== layer { layer.insertSublayer(skia.layer, above: content) }
            content.isHidden = true
            teardownTransformSession()
            // The colors of wider gamuts show where the screen shows them.
            skia.render(list, origin: origin, frame: frame, scale: scale, wideColor: window.canRepresent(.p3))
            return true
        }
        /// Draws in a layer, in the coordinates of the view.
        func paintLayer(_ targetLayer: _WindowContentLayer, origin: RenderPoint,
                        _ draw: @escaping (NativeMacRenderer, CoreGraphics.CGContext) throws -> Void) {
            targetLayer.paint = { [unowned self] target in
                if target.ctm.d > 0 {
                    target.translateBy(x: 0, y: targetLayer.bounds.height)
                    target.scaleBy(x: 1, y: -1)
                }
                target.translateBy(x: -origin.x, y: -origin.y)
                let outer = NSGraphicsContext.current
                NSGraphicsContext.current = NSGraphicsContext(cgContext: target, flipped: true)
                render { try draw($0, target) }
                NSGraphicsContext.current = outer
            }
            targetLayer.displayIfNeeded()
            targetLayer.paint = nil
        }
        func paint(_ draw: @escaping (NativeMacRenderer, CoreGraphics.CGContext) throws -> Void) {
            paintLayer(content, origin: RenderPoint(x: area.minX, y: area.minY), draw)
        }
        // The pixels of the layer are those of the view.
        let isAligned = [area.minX, area.minY, area.width, area.height].allSatisfy { ($0 * scale).rounded() == $0 * scale }
        let bounds = RenderRect(x: area.minX, y: area.minY, width: area.width, height: area.height)
        if let shown = content.shown, isAligned, renderingError == nil,
           let split = list.promotedTransform(matching: shown, activeGroup: transformSession?.group),
           split.front.commands.isEmpty {
            let maxPixels = 2_200_000.0
            let pixelArea = split.groupBounds.width * split.groupBounds.height
            let desiredPixels = pixelArea * Double(scale * scale)
            let layerScale = desiredPixels > maxPixels ? max(1.0, (maxPixels / pixelArea).squareRoot()) : Double(scale)
            if pixelArea * layerScale * layerScale <= maxPixels + 1 {
                let isReuse = transformSession != nil
                    && transformSession?.group == split.group
                    && transformSession?.groupBounds == split.groupBounds
                    && abs((transformSession?.layerScale ?? 0) - CGFloat(layerScale)) < 1e-4
                let session: _TransformedGroupSession
                if isReuse, let existing = transformSession {
                    session = existing
                } else {
                    teardownTransformSession()
                    let created = _TransformedGroupSession(group: split.group, groupBounds: split.groupBounds, layerScale: CGFloat(layerScale))
                    content.addSublayer(created.containerLayer)
                    created.groupLayer.setNeedsDisplay()
                    paintLayer(created.groupLayer, origin: RenderPoint(x: split.groupBounds.x, y: split.groupBounds.y)) {
                        try $0.render(split.group, in: $1)
                    }
                    transformSession = created
                    session = created
                }
                session.containerLayer.frame = content.bounds
                let clipOffsetX: Double
                let clipOffsetY: Double
                if let clip = split.clipRect {
                    session.clipLayer.masksToBounds = true
                    session.clipLayer.frame = CoreGraphics.CGRect(
                        x: clip.x - bounds.x, y: clip.y - bounds.y, width: clip.width, height: clip.height
                    )
                    clipOffsetX = clip.x - bounds.x
                    clipOffsetY = clip.y - bounds.y
                } else {
                    session.clipLayer.masksToBounds = false
                    session.clipLayer.frame = session.containerLayer.bounds
                    clipOffsetX = 0
                    clipOffsetY = 0
                }
                let t = split.transform
                let affine = CoreGraphics.CGAffineTransform(
                    translationX: split.groupBounds.x, y: split.groupBounds.y
                ).concatenating(
                    CoreGraphics.CGAffineTransform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)
                ).concatenating(
                    CoreGraphics.CGAffineTransform(translationX: -bounds.x - clipOffsetX, y: -bounds.y - clipOffsetY)
                )
                session.groupLayer.transform = CATransform3DMakeAffineTransform(affine)

                // Update back layer incrementally (usually empty changes once promoted).
                var totalPainted: [RenderRect] = []
                if let backShown = session.backShown {
                    let backChanges = NativeMacRenderer(imageResolver: Self.image).changes(in: split.back, from: backShown, in: bounds, pixelScale: scale)
                    if !backChanges.isEmpty {
                        totalPainted.append(contentsOf: backChanges)
                        if backChanges != [bounds] {
                            let isFlipped = content.contentsAreFlipped()
                            for change in backChanges {
                                let top = change.y - bounds.y
                                content.setNeedsDisplay(CoreGraphics.CGRect(
                                    x: change.x - bounds.x, y: isFlipped ? top : bounds.height - top - change.height,
                                    width: change.width, height: change.height))
                            }
                            paint { renderer, target in
                                for change in backChanges { try renderer.render(split.back, onlyIn: change, of: target) }
                            }
                        } else {
                            content.setNeedsDisplay()
                            paint { try $0.render(split.back, in: $1) }
                        }
                        session.backShown = split.back
                    }
                } else {
                    totalPainted.append(bounds)
                    content.setNeedsDisplay()
                    paint { try $0.render(split.back, in: $1) }
                    session.backShown = split.back
                }

                paintedAreas = totalPainted
                content.shown = list
                scheduleTransformSettle()
                return true
            }
        }
        if transformSession != nil {
            teardownTransformSession()
            content.shown = nil
        }
        if let shown = content.shown, isAligned, renderingError == nil {
            let changes = NativeMacRenderer(imageResolver: Self.image).changes(in: list, from: shown, in: bounds, pixelScale: scale)
            paintedAreas = changes
            guard !changes.isEmpty else { return true }
            if changes != [bounds] {
                let isFlipped = content.contentsAreFlipped()
                for change in changes {
                    let top = change.y - bounds.y
                    content.setNeedsDisplay(CoreGraphics.CGRect(x: change.x - bounds.x, y: isFlipped ? top : bounds.height - top - change.height,
                                                                width: change.width, height: change.height))
                }
                paint { renderer, target in
                    for change in changes { try renderer.render(list, onlyIn: change, of: target) }
                }
                content.shown = list
                return true
            }
        }
        paintedAreas = [bounds]
        content.setNeedsDisplay()
        paint { try $0.render(list, in: $1) }
        content.shown = list
        return true
    }

    private static func image(_ source: RenderImage.Source) -> CGImage? {
        if case .encoded(let data) = source { RenderImages.image(for: data) } else { nil }
    }

    private var cachedMacRenderList: (items: [DisplayListItem], scale: Double?, list: RenderDisplayList)?

    /// What draws `items`; `nil` when they cannot be drawn, which `renderingError` tells.
    private func renderList(of items: [DisplayListItem]) -> RenderDisplayList? {
        let scale = graphHost?.data.environment.value.displayScale
        if let cached = cachedMacRenderList, cached.scale == scale, Self.sameBuffer(cached.items, items) {
            return cached.list
        }
        do {
            let list = try DisplayList(items: items).renderDisplayList(pixelScale: scale)
            cachedMacRenderList = (items, scale, list)
            return list
        } catch {
            renderingError = String(describing: error)
            return nil
        }
    }

    private func render(_ items: DisplayList) {
        guard let list = renderList(of: items.items), let context = NSGraphicsContext.current?.cgContext else { return }
        render { try $0.render(list, in: context) }
    }

    /// Draws in the current context.
    private func render(_ draw: (NativeMacRenderer) throws -> Void) {
        guard let context = NSGraphicsContext.current else { return }
        let space = context.isDrawingToScreen ? context.cgContext.colorSpace ?? window?.colorSpace?.cgColorSpace : nil
        let renderer = NativeMacRenderer(imageResolver: Self.image, shadowOffsetYSign: window != nil && context.cgContext.data != nil ? 1 : -1,
                                         effectColorSpace: space)
        do {
            try draw(renderer)
            renderingError = nil
        } catch {
            renderingError = String(describing: error)
        }
    }
    #elseif os(Windows)
    /// Moves what is animated, and asks for the window to be drawn only when something in it looks different: an animation
    /// scrolled out of sight changes nothing.
    private func showNextFrame() {
        // AtomicKit slows the clock down while the frames change nothing on screen, but a view that asked for this
        // frame, such as a `TimelineView`, gets it, as in SwiftUI, whether what changes is in sight or not.
        let wakesViews = graphHost?.wakesViews(shownAt: frameDate ?? Date()) == true
        guard wakesViews || windowsFramePacer.shouldMakeFrame() else { return }
        renderPass()
        renderPassFresh = true
        let isUnchanged = (try? windowsDisplayList()).map { windowsRenderer.isShowing($0, width: frame.size.width, height: frame.size.height, scale: 1) } ?? false
        windowsFramePacer.frameMade(changedScreen: !isUnchanged)
        if isUnchanged { return }
        needsDisplay = true
    }

    private var cachedWindowsRenderList: (items: [DisplayListItem], scale: Double?, list: RenderDisplayList)?

    /// What the renderer draws, for the renderers offscreen, such as `ImageRenderer`.
    func windowsDisplayList(of items: [DisplayListItem]? = nil) throws -> RenderDisplayList {
        let source = items ?? presentedItems
        let scale = graphHost?.data.environment.value.displayScale
        if let cached = cachedWindowsRenderList, cached.scale == scale, Self.sameBuffer(cached.items, source) {
            return cached.list
        }
        let list = try DisplayList(items: source).renderDisplayList(pixelScale: scale)
        cachedWindowsRenderList = (source, scale, list)
        return list
    }

    /// Draws the views in the window: only what changed since the last frame, which the renderer keeps. When the views
    /// host views of AtomicKit, what is behind them is drawn apart, the views are drawn over it, and their fronts after.
    private func drawForWindows(_ dirtyRect: NSRect) {
        guard let window, let target = (window.renderTarget as? D2DNativeRenderTarget)?.native else { return }
        do {
            // A view that paints in the window by itself paints at its frame when nothing holds it, and at the
            // origin when one does, for the one that holds it moved the target to its frame already.
            let at = superview == nil ? frame.origin : NSPoint(x: 0, y: 0)
            let back = platformViews.prepare(presentedItems)
            let hosted = !platformViews.isEmpty
            let list = try windowsDisplayList(of: hosted ? back : presentedItems)
            let renderer: WindowsRenderer
            if hosted {
                if let kept = windowsBackRenderer { renderer = kept } else {
                    let made = WindowsRenderer(imageResolver: WindowsHostingRenderers.imageResolver)
                    windowsBackRenderer = made
                    renderer = made
                }
            } else {
                renderer = windowsRenderer
            }
            let rendered = try renderer.render(list, in: target, at: RenderPoint(x: at.x, y: at.y),
                                               width: frame.size.width, height: frame.size.height, scale: 1)
            if !rendered { needsDisplay = true }
            if hosted, let backend = window.renderTarget {
                // Each hosted view is drawn over what is behind it, and what is drawn in front of it, over it: the card
                // of a later example is behind the hosted view that follows it.
                while windowsFrontRenderers.count > platformViews.count { windowsFrontRenderers.removeLast() }
                for index in 0..<platformViews.count {
                    platformViews.drawView(at: index, in: backend, window: window, at: at)
                    let front = platformViews.front(at: index)
                    if !front.items.isEmpty {
                        if index >= windowsFrontRenderers.count {
                            windowsFrontRenderers.append(WindowsRenderer(imageResolver: WindowsHostingRenderers.imageResolver))
                        }
                        let frontList = try front.renderDisplayList(pixelScale: graphHost?.data.environment.value.displayScale)
                        _ = try windowsFrontRenderers[index].render(frontList, in: target,
                                                                    at: RenderPoint(x: at.x, y: at.y),
                                                                    width: frame.size.width, height: frame.size.height, scale: 1)
                    }
                }
            }
            // Scrolling, typing or anything else that changed what is seen brings the animations back to the full rate.
            if !renderer.paintedAreas.isEmpty { windowsFramePacer.reset() }
            renderingError = nil
        } catch {
            renderingError = String(describing: error)
        }
    }
    #endif

    /// Measures the hosted hierarchy for a given proposed layout size.
    public func sizeThatFits(in proposal: ProposedViewSize) -> CGSize {
        let layoutProp = ProposedLayoutSize(width: proposal.width, height: proposal.height)
        let measured = calculateFittingSize(proposal: layoutProp)
        return CGSize(width: measured.width, height: measured.height)
    }

    func calculateFittingSize(proposal: ProposedLayoutSize) -> NSSize {
        renderPass()
        guard let host = graphHost,
              let weakLayout = currentLayoutOutput,
              let computer: LayoutComputer = host.readWeakRootOutput(weakLayout) else {
            return NSSize(width: frame.size.width, height: frame.size.height)
        }
        #if os(macOS)
        let measured = size(of: computer.engine, proposal)
        #else
        let measured = computer.engine.size(proposal)
        #endif
        return NSSize(width: measured.width, height: measured.height)
    }

    /// The size for `proposal`, in whole points when `isWhole`.
    func calculateFittingSize(proposal: ProposedLayoutSize, isWhole: Bool) -> NSSize {
        let size = calculateFittingSize(proposal: proposal)
        return isWhole ? NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up)) : size
    }
}

#if os(macOS)
/// A view controller whose view is a view hierarchy (`SwiftUI.NSHostingController`).
@MainActor @preconcurrency
open class NSHostingController<Content: View>: AppKit.NSViewController {
    private let hosting: NSHostingView<Content>

    public init(rootView: Content) {
        hosting = NSHostingView(rootView: rootView)
        super.init(nibName: nil, bundle: nil)
    }

    /// A controller that comes from a nib or a storyboard, with its content.
    public init?(coder: NSCoder, rootView: Content) {
        hosting = NSHostingView(rootView: rootView)
        super.init(coder: coder)
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) must be implemented in a subclass and call super.init(coder:, rootView:)")
    }

    /// The root view of the hierarchy.
    public var rootView: Content {
        get { hosting.rootView }
        set { hosting.rootView = newValue }
    }

    open override func loadView() { view = hosting }

    /// What is said of the size of the view, and whether `preferredContentSize` follows it.
    public var sizingOptions: NSHostingSizingOptions = .standardBounds {
        didSet {
            hosting.sizingOptions = sizingOptions.subtracting(.preferredContentSize)
            guard sizingOptions.contains(.preferredContentSize) else { return hosting.onIdealSize = nil }
            hosting.onIdealSize = { [weak self] size in self?.preferredContentSize = size }
            preferredContentSize = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        }
    }

    /// What is done in the window with what the views ask of it, such as a title or the items of a toolbar.
    public var sceneBridgingOptions: NSHostingSceneBridgingOptions {
        get { hosting.sceneBridgingOptions }
        set { hosting.sceneBridgingOptions = newValue }
    }

    /// The safe areas the views are kept out of.
    public var safeAreaRegions: SafeAreaRegions {
        get { hosting.safeAreaRegions }
        set { hosting.safeAreaRegions = newValue }
    }

    /// The size the hierarchy takes when it is offered `size`.
    public func sizeThatFits(in size: LayoutSize) -> LayoutSize {
        hosting.calculateFittingSize(proposal: ProposedLayoutSize(size))
    }
}

/// A menu whose items are a view hierarchy (`SwiftUI.NSHostingMenu`).
@MainActor @preconcurrency
open class NSHostingMenu<Content: View>: AppKit.NSMenu {
    /// The views the items are made from.
    public var rootView: Content {
        didSet { hosting.rootView = hosted; fill() }
    }

    private let source = _MenuSource()
    private var hosting: NSHostingView<AnyView>!
    private var hosted: AnyView { AnyView(_MenuLines { rootView }._menuSource(source)) }

    public init(rootView: Content) {
        self.rootView = rootView
        super.init(title: "")
        autoenablesItems = false
        hosting = NSHostingView(unsized: hosted)
        fill()
    }

    public required init(coder: NSCoder) {
        fatalError("init(coder:) must be implemented in a subclass and call super.init(coder:, rootView:)")
    }

    /// The items follow the state of the views each time the menu is about to be shown.
    open override func update() {
        fill()
        super.update()
    }

    private func fill() {
        _ = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        items = _nativeMenuItems(for: source.entries(), hidesLooseSeparators: false)
    }
}
#else
/// A view controller that hosts a view hierarchy (`SwiftUI.NSHostingController`).
@MainActor @preconcurrency
open class NSHostingController<Content: View>: NSViewController {
    private let hosting: NSHostingView<Content>
    /// What the controller asks of the size of what holds it, when the sizing options say so.
    public var preferredContentSize: CGSize = CGSize(width: 0, height: 0)

    public init(rootView: Content) {
        hosting = NSHostingView(rootView: rootView)
        super.init()
    }

    /// The root view of the hierarchy.
    public var rootView: Content {
        get { hosting.rootView }
        set { hosting.rootView = newValue }
    }

    open override func loadView() { view = hosting }

    /// What is said of the size of the view, and whether `preferredContentSize` follows it.
    public var sizingOptions: NSHostingSizingOptions = .standardBounds {
        didSet {
            hosting.sizingOptions = sizingOptions.subtracting(.preferredContentSize)
            guard sizingOptions.contains(.preferredContentSize) else { return hosting.onIdealSize = nil }
            hosting.onIdealSize = { [weak self] size in self?.preferredContentSize = CGSize(width: size.width, height: size.height) }
            let whole = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
            preferredContentSize = CGSize(width: whole.width, height: whole.height)
        }
    }

    /// What is done in the window with what the views ask of it, such as a title or the items of a toolbar.
    public var sceneBridgingOptions: NSHostingSceneBridgingOptions {
        get { hosting.sceneBridgingOptions }
        set { hosting.sceneBridgingOptions = newValue }
    }

    /// The safe areas the views are kept out of.
    public var safeAreaRegions: SafeAreaRegions {
        get { hosting.safeAreaRegions }
        set { hosting.safeAreaRegions = newValue }
    }

    /// The size the hierarchy takes when it is offered `size`.
    public func sizeThatFits(in size: LayoutSize) -> LayoutSize {
        hosting.calculateFittingSize(proposal: ProposedLayoutSize(size))
    }
}

/// A menu whose items are a view hierarchy (`SwiftUI.NSHostingMenu`).
@MainActor @preconcurrency
open class NSHostingMenu<Content: View>: NSMenu {
    /// The views the items are made from.
    public var rootView: Content {
        didSet { hosting.rootView = hosted; fill() }
    }

    private let source = _MenuSource()
    private var hosting: NSHostingView<AnyView>!
    private var hosted: AnyView { AnyView(_MenuLines { rootView }._menuSource(source)) }

    public init(rootView: Content) {
        self.rootView = rootView
        super.init(title: "")
        autoenablesItems = false
        hosting = NSHostingView(unsized: hosted)
        fill()
    }

    /// The items follow the state of the views each time they are asked for again.
    public func fill() {
        _ = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        items = windowsMenuItems(for: source.entries())
    }
}
#endif

/// Representation of an AppKit scene hosted in SwiftUI (`SwiftUI.NSHostingSceneRepresentation`).
@MainActor @preconcurrency
open class NSHostingSceneRepresentation: @unchecked Sendable {
    public init() {}
}

