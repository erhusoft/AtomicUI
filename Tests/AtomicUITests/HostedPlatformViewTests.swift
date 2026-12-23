#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@MainActor private final class Log {
    var made = 0
    var updates: [String] = []
    var dismantled = 0
}

private final class Plate: AppKit.NSView {
    var intrinsic = NSSize(width: AppKit.NSView.noIntrinsicMetric, height: AppKit.NSView.noIntrinsicMetric)
    override var intrinsicContentSize: NSSize { intrinsic }
}

private struct PlateView: NSViewRepresentable {
    let log: Log
    var text = ""
    var intrinsic: NSSize?
    var hugging: Float = 250
    var resistance: Float = 750

    func makeNSView(context: Context) -> AppKit.NSView {
        log.made += 1
        let view = Plate()
        if let intrinsic { view.intrinsic = intrinsic }
        for axis in [AppKit.NSLayoutConstraint.Orientation.horizontal, .vertical] {
            view.setContentHuggingPriority(.init(hugging), for: axis)
            view.setContentCompressionResistancePriority(.init(resistance), for: axis)
        }
        return view
    }

    func updateNSView(_ nsView: AppKit.NSView, context: Context) { log.updates.append(text) }
    static func dismantleNSView(_ nsView: AppKit.NSView, coordinator: Log) { coordinator.dismantled += 1 }
    func makeCoordinator() -> Log { log }
}

@MainActor private func plate(in view: AppKit.NSView) -> AppKit.NSView? {
    if view is Plate { return view }
    return view.subviews.lazy.compactMap { plate(in: $0) }.first
}

private final class Model: ObservableObject {
    @Published var text = "one"
    @Published var other = 0
    @Published var isShown = true
}

@MainActor @Suite(.serialized) struct HostedPlatformViewTests {
    @Test func anAppKitViewIsShownWhereItIsLaidOut() throws {
        let log = Log()
        let screen = Screen(VStack(spacing: 0) {
            Color.red.frame(height: 50)
            PlateView(log: log).frame(width: 100, height: 40)
        }.frame(width: 240, height: 200, alignment: .topLeading))
        let view = try #require(plate(in: screen.hosting))
        #expect(view.convert(view.bounds, to: screen.hosting) == NSRect(x: 70, y: 50, width: 100, height: 40))
        #expect(log.made == 1 && log.updates.first == "")
    }

    private struct Changing: View {
        @ObservedObject var model: Model
        let log: Log
        var body: some View {
            VStack {
                Text("\(model.other)")
                if model.isShown { PlateView(log: log, text: model.text) }
            }
        }
    }

    @Test func itIsMadeOnceUpdatedAndLetGo() throws {
        let log = Log(), model = Model()
        let screen = Screen(Changing(model: model, log: log))
        model.text = "two"
        screen.settle()
        #expect(log.made == 1 && log.updates.last == "two" && log.dismantled == 0)
        model.isShown = false
        screen.settle()
        #expect(plate(in: screen.hosting) == nil)
        #expect(log.dismantled == 1)
        model.isShown = true
        screen.settle()
        #expect(log.made == 2 && plate(in: screen.hosting) != nil)
    }

    private func size(_ view: PlateView, in proposal: ProposedViewSize) -> CGSize {
        NSHostingView(rootView: view).sizeThatFits(in: proposal)
    }

    @Test func itsSizeFollowsItsContentAndPriorities() {
        let log = Log(), small = NSSize(width: 40, height: 20)
        #expect(size(PlateView(log: log), in: .init(width: 100, height: 70)) == CGSize(width: 100, height: 70))
        #expect(size(PlateView(log: log), in: .init(width: nil, height: nil)) == .zero)
        #expect(size(PlateView(log: log, intrinsic: small), in: .init(width: nil, height: nil)) == CGSize(width: 40, height: 20))
        #expect(size(PlateView(log: log, intrinsic: small), in: .init(width: 100, height: 10)) == CGSize(width: 100, height: 20))
        #expect(size(PlateView(log: log, intrinsic: small, hugging: 750, resistance: 250),
                     in: .init(width: 100, height: 10)) == CGSize(width: 40, height: 10))
    }

    @Test func scrollingMovesAndCutsIt() throws {
        let log = Log()
        let screen = Screen(ScrollView {
            VStack(spacing: 0) {
                PlateView(log: log).frame(width: 100, height: 60)
                Color.red.frame(height: 600)
            }
        })
        let view = try #require(plate(in: screen.hosting))
        #expect(view.convert(view.bounds, to: screen.hosting).minY == 0)
        screen.scroll(y: -40)
        #expect(view.convert(view.bounds, to: screen.hosting).minY == -40)
        let container = try #require(view.superview?.superview)
        #expect(container.clipsToBounds && container.frame.minY == 0)
    }

    @Test func whatIsInFrontIsDrawnOverItAndTakesThePointer() throws {
        let log = Log()
        let screen = Screen(ZStack {
            PlateView(log: log)
            Button("Over") {}.frame(width: 80, height: 30)
        }, width: 200, height: 200)
        let subviews = screen.hosting.subviews
        let view = try #require(plate(in: screen.hosting))
        let container = try #require(subviews.firstIndex { view.isDescendant(of: $0) })
        #expect(subviews.count == 2 && container == 0)
        #expect(screen.hosting.hitTest(NSPoint(x: 10, y: 10)) === view)
        #expect(screen.hosting.hitTest(NSPoint(x: 100, y: 100)) === screen.hosting)
    }

    @Test func opacityReachesIt() throws {
        let screen = Screen(PlateView(log: Log()).opacity(0.5))
        let view = try #require(plate(in: screen.hosting))
        #expect(view.superview?.superview?.alphaValue == 0.5)
    }

    private final class Controller: AppKit.NSViewController {
        override func loadView() { view = Plate() }
    }

    private struct ControllerView: NSViewControllerRepresentable {
        func makeNSViewController(context: Context) -> Controller { Controller() }
        func updateNSViewController(_ nsViewController: Controller, context: Context) {}
    }

    @Test func aViewControllerIsShownToo() throws {
        let screen = Screen(ControllerView().frame(width: 60, height: 40))
        #expect(plate(in: screen.hosting)?.frame.size == NSSize(width: 60, height: 40))
    }
}

@MainActor private func window(_ content: AppKit.NSView, _ style: AppKit.NSWindow.StyleMask) -> AppKit.NSWindow {
    let window = AppKit.NSWindow(contentRect: NSRect(x: 100, y: 100, width: 300, height: 200), styleMask: style,
                                 backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = content
    content.layoutSubtreeIfNeeded()
    return window
}

@MainActor private final class Places {
    var global = CGRect.zero
    var events: [String] = []
}

@MainActor @Suite(.serialized) struct WindowPresenceTests {
    private struct Placed: View {
        let places: Places
        var body: some View {
            Color.red.onGeometryChange(for: LayoutRect.self) { $0.frame(in: CoordinateSpace.global) } action: {
                places.global = CGRect(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height)
            }
        }
    }

    @Test func theGlobalSpaceStartsAtTheTopOfTheWindow() {
        let places = Places()
        let titled = window(NSHostingView(rootView: Placed(places: places)), .titled)
        titled.contentView?.layout()
        #expect(places.global == CGRect(x: 0, y: titled.frame.height - 200, width: 300, height: 200))
        #expect(places.global.minY > 20)
        titled.contentView = nil
        titled.close()
        let plain = window(NSHostingView(rootView: Placed(places: places)), .borderless)
        plain.contentView?.layout()
        #expect(places.global == CGRect(x: 0, y: 0, width: 300, height: 200))
        plain.contentView = nil
        plain.close()
    }

    private struct Living: View {
        let places: Places
        var body: some View {
            Color.red
                .onAppear { places.events.append("appear") }
                .onDisappear { places.events.append("disappear") }
        }
    }

    @Test func viewsGoAwayWithTheirHostAndNotWithTheWindow() {
        let places = Places()
        let host = NSHostingView(rootView: Living(places: places))
        let holder = window(host, .titled)
        #expect(places.events == ["appear"])
        holder.orderFrontRegardless()
        holder.orderOut(nil)
        holder.close()
        #expect(places.events == ["appear"])
        holder.contentView = nil
        #expect(places.events == ["appear", "disappear"])
        host.layout()
        #expect(places.events == ["appear", "disappear"])
        holder.contentView = host
        host.layoutSubtreeIfNeeded()
        host.layout()
        #expect(places.events == ["appear", "disappear", "appear"])
        holder.contentView = nil
    }

    @Test func viewsGoAwayWhenTheirHostIsLetGo() {
        let places = Places()
        autoreleasepool {
            let host = NSHostingView(rootView: Living(places: places))
            host.layout()
            #expect(places.events == ["appear"])
        }
        #expect(places.events == ["appear", "disappear"])
    }
}

@MainActor @Suite struct ScrollBarRoomTests {
    private func contentWidth(_ axes: Axis.Set = .vertical, height: Double = 600,
                              indicators: ScrollIndicatorVisibility = .automatic, shows: Bool = true,
                              gutter: Double = 15) -> Double {
        let host = NSHostingView(rootView: ScrollView(axes, showsIndicators: shows) { Color.red.frame(height: height) }
            .scrollIndicators(indicators))
        host.graphHost?.data.environment.value._scrollerGutter = gutter
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        host.layout()
        let red = host.presentedItems.first { if case .fillRect? = $0.content { true } else { false } }
        return red.map { Double($0.size.width) } ?? 0
    }

    @Test func aBarThatIsAlwaysShownTakesRoomFromContentThatScrolls() {
        #expect(contentWidth() == 285)
        #expect(contentWidth(indicators: .hidden) == 285)
        #expect(contentWidth(height: 60) == 300)
        #expect(contentWidth(indicators: .never) == 300)
        #expect(contentWidth(shows: false) == 300)
        #expect(contentWidth(gutter: 0) == 300)
    }
}

@MainActor @Suite(.serialized) struct ToolbarItemSizeTests {
    private struct Titled: View {
        @ObservedObject var model: Model
        var body: some View {
            Color.red.toolbar {
                ToolbarItem(placement: .principal) {
                    HStack { Text("taskflow.json"); if model.other > 0 { Text("Edited since the last save") } }
                }
            }
        }
    }

    @Test func anItemGrowsWithItsContent() throws {
        let model = Model()
        let host = NSHostingView(rootView: Titled(model: model))
        host.sceneBridgingOptions = .all
        host.sizingOptions = []
        let holder = window(host, [.titled, .resizable])
        holder.setContentSize(NSSize(width: 900, height: 200))
        holder.orderFrontRegardless()
        host.layout()
        holder.layoutIfNeeded()
        let item = try #require(holder.toolbar?.items.compactMap(\.view).first)
        let before = item.frame.width
        model.other = 1
        host.layout()
        holder.contentView?.superview?.layoutSubtreeIfNeeded()
        let asked = (item as? NSHostingView<AnyView>)?.calculateFittingSize(proposal: .unspecified).width ?? 0
        #expect(before > 50 && item.frame.width > before + 100)
        #expect(item.frame.width >= asked)
        holder.contentView = nil
        holder.close()
    }
}
#endif
