#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// The pointer over what a host draws, with times from when it was made.
@MainActor struct Pointer {
    let host: GraphHost
    let time = ProcessInfo.processInfo.systemUptime + 1

    func down(_ x: Double, _ y: Double, at offset: Double = 0) {
        host.send(.down(LayoutPoint(x: x, y: y), time: time + offset))
    }

    func move(_ x: Double, _ y: Double, at offset: Double = 0.1) {
        host.send(.move(LayoutPoint(x: x, y: y), time: time + offset))
    }

    func up(_ x: Double, _ y: Double, at offset: Double = 0.2) {
        host.send(.up(LayoutPoint(x: x, y: y), time: time + offset))
    }

    func wait(_ offset: Double) { host.advanceLongPress(at: time + offset) }
}

@MainActor @Suite(.serialized) struct PointerGestureIntegrationTests {
    @Test func dragRecognizesAtTheThresholdAndFinishesOutsideItsView() throws {
        var changes: [DragGesture.Value] = []
        var ends: [DragGesture.Value] = []
        let screen = Screen(Color.blue.frame(width: 80, height: 60)
            .gesture(AnyGesture(DragGesture(minimumDistance: 10)
                .onChanged { changes.append($0) }.onEnded { ends.append($0) })), width: 120, height: 100)
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(30, 30)
        pointer.move(36, 30)
        pointer.up(36, 30)
        #expect(changes.isEmpty && ends.isEmpty)

        pointer.down(30, 30, at: 1)
        pointer.move(36, 38, at: 1.1)
        #expect(changes.map(\.translation) == [CGSize(width: 6, height: 8)])
        pointer.up(130, 35, at: 1.2)
        #expect(ends.map(\.translation) == [CGSize(width: 100, height: 5)])
        #expect(ends.first?.startLocation == changes.first?.startLocation)
        #expect((ends.first?.time ?? .distantPast) > (changes.first?.time ?? .distantFuture))
    }

    @Test func spatialTapReportsNamedCoordinatesAndDistinguishesDoubleTaps() throws {
        var taps: [CGPoint] = []
        let screen = Screen(HStack(spacing: 0) {
            Color.clear.frame(width: 30, height: 80)
            Color.blue.frame(width: 60, height: 80)
                .gesture(SpatialTapGesture(count: 2, coordinateSpace: .named("row")).onEnded { taps.append($0.location) })
        }.coordinateSpace(name: "row").frame(width: 90, height: 80), width: 90, height: 80)
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(50, 20)
        pointer.up(51, 22, at: 0.05)
        #expect(taps.isEmpty)
        pointer.down(57, 25, at: 0.15)
        pointer.up(58, 26, at: 0.2)
        #expect(taps == [CGPoint(x: 58, y: 26)])

        pointer.down(50, 20, at: 1)
        pointer.up(51, 22, at: 1.05)
        pointer.wait(1.6)
        #expect(taps.count == 1)
    }

    @Test func spatialEventsKeepAnIdentityAndReportReleaseAndCancellation() throws {
        var changes: [SpatialEventCollection.Event] = []
        var ends: [SpatialEventCollection.Event] = []
        let screen = Screen(Color.blue.gesture(SpatialEventGesture(coordinateSpace: .global)
            .onChanged { changes.append(contentsOf: $0) }
            .onEnded { ends.append(contentsOf: $0) }))
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(30, 40)
        pointer.move(60, 55)
        pointer.up(80, 70)
        #expect(changes.map(\.location) == [CGPoint(x: 30, y: 40), CGPoint(x: 60, y: 55)])
        #expect(changes.map(\.phase) == [.began, .active])
        #expect(ends.first?.phase == .ended)
        #expect(ends.first?.kind == .pointer)
        #expect(Set((changes + ends).map(\.id)).count == 1)

        pointer.down(44, 45, at: 1)
        #expect(pointer.host.cancelGestureInteractions())
        #expect(changes.last?.phase == .cancelled)
        #expect(changes.last?.id != ends.first?.id)
        #expect(ends.count == 1)
    }

    @Test func simultaneousDragAndSpatialEventsDeliverBothValues() throws {
        var changes: [SimultaneousGesture<DragGesture, SpatialEventGesture>.Value] = []
        var ended: SimultaneousGesture<DragGesture, SpatialEventGesture>.Value?
        let screen = Screen(Color.blue.gesture(DragGesture(minimumDistance: 9)
            .simultaneously(with: SpatialEventGesture())
            .onChanged { changes.append($0) }.onEnded { ended = $0 }))
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(20, 20)
        #expect(changes.first?.first == nil)
        #expect(changes.first?.second?.first?.location == CGPoint(x: 20, y: 20))
        pointer.move(45, 21)
        #expect(changes.last?.first?.translation.width == 25)
        #expect(changes.last?.second?.first?.location == CGPoint(x: 45, y: 21))
        pointer.up(55, 21)
        #expect(ended?.first?.translation.width == 35)
        #expect(ended?.second?.first?.phase == .ended)
    }

    @Test func exclusiveDragFallsBackToTapAndSuppressesTheLosingCallbacks() throws {
        var events: [String] = []
        let screen = Screen(Color.blue.gesture(DragGesture(minimumDistance: 8)
            .onChanged { _ in events.append("drag change") }
            .onEnded { _ in events.append("drag end") }
            .exclusively(before: SpatialTapGesture().onEnded { _ in events.append("tap") })
            .onEnded {
                switch $0 {
                case .first: events.append("first")
                case .second: events.append("second")
                }
            }))
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(20, 20)
        pointer.up(21, 20, at: 0.05)
        #expect(events == ["tap", "second"])

        events = []
        pointer.down(20, 20, at: 1)
        pointer.move(29, 20, at: 1.1)
        pointer.up(29, 20, at: 1.2)
        #expect(events == ["drag change", "drag end", "first"])
    }

    @Test func exclusiveLongPressDelaysTheAlternativeAndDiscardsItOnSuccess() throws {
        var events: [String] = []
        let screen = Screen(Color.blue.gesture(LongPressGesture(minimumDuration: 0.3, maximumDistance: 10)
            .onEnded { _ in events.append("held") }
            .exclusively(before: DragGesture(minimumDistance: 4).onEnded { _ in events.append("drag") })))
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(20, 20)
        pointer.move(25, 20)
        #expect(events.isEmpty)
        pointer.wait(0.4)
        pointer.up(25, 20, at: 0.45)
        #expect(events == ["held"])

        events = []
        pointer.down(20, 20, at: 1)
        pointer.move(40, 20, at: 1.1)
        pointer.up(45, 20, at: 1.2)
        #expect(events == ["drag"])
    }

    @Test func aHeldTapFailsOnItsDeadlineAndLetsTheLongPressWinBeforeRelease() throws {
        var events: [String] = []
        let screen = Screen(Color.blue.gesture(SpatialTapGesture().onEnded { _ in events.append("tap") }
            .exclusively(before: LongPressGesture(minimumDuration: 0.4).onEnded { _ in events.append("held") })))
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(20, 20)
        pointer.wait(0.4)
        #expect(events.isEmpty)
        pointer.wait(0.51)
        #expect(events == ["held"])
        pointer.up(20, 20, at: 0.6)
        #expect(events == ["held"])
    }

    @Test func simultaneousModifiersAreCapturedEvenWhenAButtonTakesThePress() throws {
        var events: [String] = []
        let screen = Screen(Button("Control") { events.append("button") }
            .frame(width: 130, height: 80)
            .simultaneousGesture(SpatialEventGesture().onEnded { _ in events.append("spatial") }),
            width: 130, height: 80)
        let pointer = Pointer(host: try #require(screen.hosting.graphHost))
        pointer.down(65, 40)
        pointer.up(65, 40, at: 0.05)
        #expect(events == ["button", "spatial"])
    }

    @Test func simultaneousMagnificationAndRotationWaitForBothStreams() throws {
        var ends: [SimultaneousGesture<MagnifyGesture, RotateGesture>.Value] = []
        let screen = Screen(Color.blue.gesture(MagnifyGesture()
            .simultaneously(with: RotateGesture()).onEnded { ends.append($0) }))
        let host = try #require(screen.hosting.graphHost)
        let point = LayoutPoint(x: 40, y: 40)
        host.send(trackpad: .magnification, at: point, delta: 0, phase: .began)
        host.send(trackpad: .rotation, at: point, delta: 0, phase: .began)
        host.send(trackpad: .magnification, at: point, delta: 0.3, phase: .changed)
        host.send(trackpad: .rotation, at: point, delta: 15, phase: .changed)
        host.send(trackpad: .magnification, at: point, delta: 0, phase: .ended)
        #expect(ends.isEmpty)
        host.send(trackpad: .rotation, at: point, delta: 0, phase: .ended)
        #expect(ends.count == 1)
        #expect(ends.first?.first?.magnification == 1.3)
        #expect(ends.first?.second?.rotation == .degrees(15))
    }

    @Test func anExclusiveTrackpadGestureCannotRestartFromTheLosingStream() throws {
        var events: [String] = []
        let screen = Screen(Color.blue.gesture(MagnifyGesture().onEnded { _ in events.append("pinch") }
            .exclusively(before: RotateGesture().onChanged { _ in events.append("rotation change") }
                .onEnded { _ in events.append("rotation end") })))
        let host = try #require(screen.hosting.graphHost)
        let point = LayoutPoint(x: 40, y: 40)
        host.send(trackpad: .magnification, at: point, delta: 0, phase: .began)
        host.send(trackpad: .rotation, at: point, delta: 0, phase: .began)
        host.send(trackpad: .rotation, at: point, delta: 12, phase: .changed)
        #expect(events.isEmpty)
        host.send(trackpad: .magnification, at: point, delta: 0.2, phase: .changed)
        host.send(trackpad: .magnification, at: point, delta: 0, phase: .ended)
        host.send(trackpad: .rotation, at: point, delta: 20, phase: .changed)
        host.send(trackpad: .rotation, at: point, delta: 0, phase: .ended)
        #expect(events == ["pinch"])
    }

}
#endif
