#if os(macOS)
import AppKit
import Observation
import Testing
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

/// The popover on macOS is the system's: attached to its view with the system's arrow, closed by a press elsewhere.
@MainActor @Suite(.serialized) struct SystemPopoverTests {
    private struct Panel: View {
        var body: some View {
            VStack(alignment: .leading) {
                Text("Details inside the popover")
                Text("Second line")
            }
            .frame(width: 260, height: 120)
        }
    }

    private final class PresentingWindow: NSWindow {
        var reportsKey = false
        override var isKeyWindow: Bool { reportsKey || super.isKeyWindow }
    }

    /// A window with a button-sized view in it, as the presenting view leaves behind itself.
    private func makeWindow() -> (PresentingWindow, AppKit.NSView) {
        let window = PresentingWindow(contentRect: NSRect(x: 200, y: 200, width: 340, height: 240),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = AppKit.NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 240))
        window.contentView = content
        let anchor = AppKit.NSView(frame: NSRect(x: 40, y: 180, width: 60, height: 24))
        content.addSubview(anchor)
        window.orderFrontRegardless()
        return (window, anchor)
    }

    /// The rect of the anchor view, as the presenting view reports it, with the anchor as the view it is attached to.
    private let anchorFrame = LayoutRect(x: 0, y: 0, width: 60, height: 24)

    @Test func thePopoverIsShownByTheSystemAttachedToTheViewAndReportsItsClosing() async throws {
        let (window, anchor) = makeWindow()
        let isPresented = Binding(get: { Self.shown }, set: { Self.shown = $0 })
        let coordinator = _SystemPopoverCoordinator()
        let popover = coordinator.popover

        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.bounds), edge: nil, isDark: false),
                           frame: anchorFrame, in: anchor)
        #expect(!popover.isShown, "nothing is shown while the binding is false")

        Self.shown = true
        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.bounds), edge: nil, isDark: false),
                           frame: anchorFrame, in: anchor)
        try await Task.sleep(for: .milliseconds(300))
        #expect(popover.isShown)
        #expect(_popoverSize(popover.contentSize) == NSSize(width: 260, height: 120))
        #expect(popover.behavior == .transient, "a press anywhere else closes it")

        // The system closing the popover, as it does when pressed elsewhere, turns the binding off.
        popover.close()
        // The system closes it with an animation, and says so when it has finished.
        for _ in 0..<40 where Self.shown { try await Task.sleep(for: .milliseconds(100)) }
        #expect(Self.shown == false)
        #expect(!popover.isShown)

        // Turning the binding off closes it from the inside too, as its Done button does.
        Self.shown = true
        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.bounds), edge: nil, isDark: false),
                           frame: anchorFrame, in: anchor)
        try await Task.sleep(for: .milliseconds(300))
        #expect(popover.isShown)
        Self.shown = false
        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.bounds), edge: nil, isDark: false),
                           frame: anchorFrame, in: anchor)
        for _ in 0..<40 where popover.isShown { try await Task.sleep(for: .milliseconds(100)) }
        #expect(!popover.isShown)
        window.close()
    }

    @Test func aFixedScrollPanelKeepsItsSizeAndAnOutsideClickClosesIt() async throws {
        let (window, anchor) = makeWindow()
        defer { window.close() }
        var shown = true
        let binding = Binding(get: { shown }, set: { shown = $0 })
        let coordinator = _SystemPopoverCoordinator()
        coordinator.popover.animates = false
        window.reportsKey = true
        let modifier = _SystemPopover(isPresented: binding, panel: {
            ScrollView {
                VStack {
                    Text("Graph Options")
                    Button("Run Force Layout") {}.buttonStyle(.borderedProminent)
                    Toggle("All Declarations", isOn: .constant(true)).toggleStyle(.checkbox)
                    Slider(value: .constant(0.5))
                    ForEach(0..<40) { Text("Option \($0)") }
                }
                .padding(16)
            }
                .frame(width: 300, height: 420)
        }, anchor: .rect(.bounds), edge: nil, isDark: true)
        coordinator.update(modifier, frame: anchorFrame, in: anchor)

        let hosting = try #require(coordinator.hosting)
        let panelWindow = try #require(hosting.window)
        #expect(_popoverSize(coordinator.popover.contentSize) == NSSize(width: 300, height: 420))
        hosting.layout()
        let controls = hosting.presentedItems.compactMap {
            if case let .control(control)? = $0.content { return control }
            return nil
        }
        #expect(controls.contains { $0.kind == .pushButton && $0.isProminent && $0.isActive && $0.isDark })
        #expect(controls.contains { $0.kind == .checkbox && $0.isOn && $0.isActive && $0.isDark })
        #expect(controls.contains { $0.kind == .slider && $0.isActive && $0.isDark })

        func titleY(in hosting: AtomicUI.NSHostingView<AnyView>) throws -> Double {
            try #require(hosting.presentedItems.first {
                if case let .text(title, _, _, _, _, _, _, _, _)? = $0.content { return title == "Graph Options" }
                return false
            }).frame.y
        }

        let initialTitleY = try titleY(in: hosting)
        #expect(initialTitleY >= 0)
        _ = hosting.graphHost?.send(scrollAt: LayoutPoint(x: 140, y: 180), deltaX: 0, deltaY: -180)
        hosting.layout()
        #expect(try titleY(in: hosting) < initialTitleY)

        func press(in target: NSWindow, at point: NSPoint) throws {
            let event = try #require(AppKit.NSEvent.mouseEvent(
                with: .leftMouseDown, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            AppKit.NSApplication.shared.sendEvent(event)
        }

        try press(in: panelWindow, at: NSPoint(x: 20, y: 20))
        #expect(shown && coordinator.popover.isShown)

        try press(in: window, at: NSPoint(x: 20, y: 20))
        for _ in 0..<20 where shown { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!shown)
        #expect(!coordinator.popover.isShown)

        shown = true
        coordinator.update(modifier, frame: anchorFrame, in: anchor)
        let reopened = try #require(coordinator.hosting)
        reopened.layout()
        #expect(try titleY(in: reopened) == initialTitleY)
    }

    /// The system leaves room for the arrow around what is shown, which stays there while the popover is open.
    @Test func whatIsShownStaysBesideTheArrowWhenSomethingChanges() throws {
        let (window, anchor) = makeWindow()
        defer { window.close() }
        let binding = Binding.constant(true)
        let coordinator = _SystemPopoverCoordinator()
        coordinator.popover.animates = false
        func show(_ text: String, height: Double) throws -> NSRect {
            coordinator.update(_SystemPopover(isPresented: binding, panel: { Text(text).frame(width: 260, height: height) },
                                              anchor: .rect(.bounds), edge: nil, isDark: false),
                               frame: anchorFrame, in: anchor)
            #expect(_popoverSize(coordinator.popover.contentSize) == NSSize(width: 260, height: height))
            let hosting = try #require(coordinator.hosting)
            hosting.window?.layoutIfNeeded()
            return hosting.frame
        }

        let first = try show("One", height: 120)
        #expect(first.minX > 0 && first.minY > 0 && first.size == NSSize(width: 260, height: 120))
        #expect(try show("Another", height: 120) == first)
        #expect(try show("Another", height: 160) == NSRect(origin: first.origin, size: NSSize(width: 260, height: 160)))
        coordinator.popover.close()
    }

    /// It has the size that what it shows takes on its own, however small, as in SwiftUI.
    @Test func thePopoverIsAsLargeAsWhatItShows() throws {
        func size<Panel: View>(_ panel: Panel) throws -> NSSize {
            let (window, anchor) = makeWindow()
            defer { window.close() }
            let binding = Binding.constant(true)
            let coordinator = _SystemPopoverCoordinator()
            coordinator.popover.animates = false
            coordinator.update(_SystemPopover(isPresented: binding, panel: { panel }, anchor: .rect(.bounds), edge: nil, isDark: false),
                               frame: anchorFrame, in: anchor)
            defer { coordinator.popover.close() }
            #expect(try #require(coordinator.hosting).frame.size == _popoverSize(coordinator.popover.contentSize))
            return _popoverSize(coordinator.popover.contentSize)
        }

        #expect(try size(Color.red) == NSSize(width: 10, height: 10))
        #expect(try size(Color.red.frame(width: 40, height: 30)) == NSSize(width: 40, height: 30))
        #expect(try size(ScrollView { Color.red.frame(width: 90, height: 200) }) == NSSize(width: 90, height: 200))
        let text = try size(Text("Graph Options").padding(16))
        #expect(text.height == 48 && text.width < 180)
        // Where it asks for nothing and has no limit, there is room for it all the same.
        let list = List { ForEach(0..<4) { Text("Row \($0)") } }
        #expect(try size(list) == NSSize(width: 250, height: 250))
        #expect(try size(list.frame(width: 80)) == NSSize(width: 80, height: 250))
        #expect(try size(list.frame(minHeight: 100)) == NSSize(width: 250, height: 100))
    }

    @Observable final class PanelState {
        var height = 100.0
    }

    private struct Growing: View {
        let state: PanelState
        var body: some View { Color.red.frame(width: 200, height: state.height) }
    }

    /// It follows what it shows when that changes on its own, and not because of the view that presents it.
    @Test func thePopoverGrowsWithWhatItShows() async throws {
        let (window, anchor) = makeWindow()
        defer { window.close() }
        let binding = Binding.constant(true)
        let coordinator = _SystemPopoverCoordinator()
        coordinator.popover.animates = false
        let state = PanelState()
        coordinator.update(_SystemPopover(isPresented: binding, panel: { Growing(state: state) }, anchor: .rect(.bounds), edge: nil,
                                          isDark: false), frame: anchorFrame, in: anchor)
        defer { coordinator.popover.close() }
        let hosting = try #require(coordinator.hosting)
        hosting.layout()
        #expect(_popoverSize(coordinator.popover.contentSize) == NSSize(width: 200, height: 100))
        let origin = hosting.frame.origin
        state.height = 160
        for _ in 0..<80 where coordinator.popover.contentSize.height != 160 { try await Task.sleep(for: .milliseconds(25)) }
        #expect(_popoverSize(coordinator.popover.contentSize) == NSSize(width: 200, height: 160))
        #expect(hosting.frame == NSRect(origin: origin, size: NSSize(width: 200, height: 160)))
    }

    @Observable final class ToolbarState {
        var showsOptions = false
    }

    private struct ToolbarContent: View {
        @Bindable var state: ToolbarState

        var body: some View {
            Color.clear.toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Graph Options") { state.showsOptions.toggle() }
                        .popover(isPresented: $state.showsOptions) {
                            ScrollView { Text("Display") }.frame(width: 300, height: 420)
                        }
                }
            }
        }
    }

    @Test func aToolbarPopoverMountsItsAnchorInTheNativeWindowAndDismisses() async throws {
        let state = ToolbarState()
        let hostingWindow = WindowGroup("Toolbar popover") { ToolbarContent(state: state) }.makeNativeWindow()
        let window = try #require(hostingWindow.nativeAppKitWindow)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.orderFrontRegardless()

        state.showsOptions = true
        var panel: NSHostingView<AnyView>?
        for _ in 0..<40 {
            window.contentView?.layout()
            for item in window.toolbar?.items ?? [] { item.view?.layout() }
            panel = NSApp.windows.compactMap { $0.contentView as? NSHostingView<AnyView> }
                .first { $0.window?.isVisible == true && $0.window !== window }
            if panel != nil { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        let popoverHosting = try #require(panel, "the popover of the toolbar item is shown in its own window")
        #expect(popoverHosting.frame.size == NSSize(width: 300, height: 420))
        let event = try #require(AppKit.NSEvent.mouseEvent(
            with: .leftMouseDown, location: NSPoint(x: 100, y: 100), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        AppKit.NSApplication.shared.sendEvent(event)
        for _ in 0..<40 where state.showsOptions { try await Task.sleep(for: .milliseconds(25)) }
        #expect(!state.showsOptions)
    }

    @Test func closingFromBindingEndsLifecycleAndFiresOnDisappear() throws {
        let (window, anchor) = makeWindow()
        defer { window.close() }
        var isPresented = true
        let binding = Binding(get: { isPresented }, set: { isPresented = $0 })
        let coordinator = _SystemPopoverCoordinator()
        coordinator.popover.animates = false

        var events: [String] = []
        let modifier = _SystemPopover(isPresented: binding, panel: {
            Text("Pop")
                .frame(width: 100, height: 60)
                .onAppear { events.append("+pop") }
                .onDisappear { events.append("-pop") }
        }, anchor: .rect(.bounds), edge: nil, isDark: false)

        coordinator.update(modifier, frame: anchorFrame, in: anchor)
        let hosting = try #require(coordinator.hosting)
        hosting.layout()
        #expect(events == ["+pop"])

        isPresented = false
        coordinator.update(modifier, frame: anchorFrame, in: anchor)
        #expect(events == ["+pop", "-pop"])
        #expect(coordinator.hosting == nil)
    }

    private static var shown = false
}

@Observable private final class EdgeState {
    var edge: Edge?
    var shows = false
}

private struct EdgePopover: View {
    @Bindable var state: EdgeState

    var body: some View {
        Button("Empty cart") { state.shows = true }
            .popover(isPresented: $state.shows, arrowEdge: state.edge) {
                Text("All items will be removed.").padding(8).frame(width: 200)
            }
            // In the middle of the window, so both sides have room and the arrow decides.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The popover of a hosted window opens on the side that its arrow names, as SwiftUI does, over the anchor for an
/// arrow to its top or for none: the hosting counts its y from the top, and the system reads the edge in the
/// coordinates of the view it is attached to.
@MainActor @Suite(.serialized) struct SystemPopoverEdgeTests {
    @MainActor private static var hostedWindow: AppKit.NSWindow?

    /// Where the popover of the hosted window opened on, compared with the anchor in the middle of its window: "above"
    /// or "below". `before` are the windows there were before the test showed any: the popover comes in a window of its
    /// own, made for it, which the system keeps for the ones that follow.
    private func sideOfPopover(state: EdgeState, edge: Edge?, before: Set<ObjectIdentifier>) async throws -> String {
        let window = try #require(Self.hostedWindow)
        state.edge = edge
        state.shows = true
        var panel: NSHostingView<AnyView>?
        for _ in 0..<40 {
            window.contentView?.layout()
            panel = AppKit.NSApp.windows
                .filter { $0 !== window && !before.contains(ObjectIdentifier($0)) }
                .compactMap { $0.contentView as? NSHostingView<AnyView> }
                .first { $0.window?.isVisible == true }
            if panel != nil { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        let popoverWindow = try #require(panel?.window, "the popover is shown in its own window")
        let side = popoverWindow.frame.midY > window.frame.midY ? "above" : "below"
        state.shows = false
        for _ in 0..<40 where popoverWindow.isVisible { try await Task.sleep(for: .milliseconds(25)) }
        return side
    }

    @Test func thePopoverOpensOverItsAnchorByDefaultAndItsArrowPointsAtTheEdgeItIsGiven() async throws {
        let state = EdgeState()
        let hosting = WindowGroup("Edge popover") { EdgePopover(state: state) }.makeNativeWindow()
        let window = try #require(hosting.nativeAppKitWindow)
        window.isReleasedWhenClosed = false
        Self.hostedWindow = window
        defer { Self.hostedWindow = nil; window.close() }
        // Low on the screen, so that there is room under the anchor as well as over it, wherever windows cascade.
        if let screen = window.screen {
            window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 120, y: screen.visibleFrame.minY + 20))
        }
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(200))
        let before = Set(AppKit.NSApp.windows.map(ObjectIdentifier.init))

        // The default of SwiftUI opens it over the anchor, and an arrow to its top does too; one to its
        // bottom opens it under it.
        #expect(try await sideOfPopover(state: state, edge: nil, before: before) == "above")
        #expect(try await sideOfPopover(state: state, edge: .top, before: before) == "above")
        #expect(try await sideOfPopover(state: state, edge: .bottom, before: before) == "below")
    }
}
#endif
