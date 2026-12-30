#if canImport(AppKit)
import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) @testable import AtomicCore

/// Gestures that keep some state, follow others or are made of others.
@MainActor @Suite(.serialized) struct GestureStateTests {
    private final class Log { var lines: [String] = [] }

    private struct Dragged: View {
        @GestureState private var offset = 0.0
        let log: Log

        var body: some View {
            let _ = log.lines.append("body \(offset)")
            Color.blue.gesture(DragGesture(minimumDistance: 0)
                .updating($offset) { value, state, _ in state = value.translation.width })
        }
    }

    private func pointer<V: View>(_ view: V) throws -> (Screen<V>, Pointer) {
        let screen = Screen(view, width: 100, height: 100)
        return (screen, Pointer(host: try #require(screen.hosting.graphHost)))
    }

    @Test func stateFollowsTheGestureAndGoesBackWhenItEnds() throws {
        let log = Log()
        let (screen, pointer) = try pointer(Dragged(log: log))
        screen.settle()
        pointer.down(10, 10)
        pointer.move(35, 10, at: 0.1)
        screen.settle()
        #expect(log.lines.last == "body 25.0")
        pointer.up(35, 10, at: 0.2)
        screen.settle()
        #expect(log.lines.last == "body 0.0")
    }

    @Test func stateGoesBackWhenTheGestureIsCancelled() throws {
        let log = Log()
        let (screen, pointer) = try pointer(Dragged(log: log))
        pointer.down(10, 10)
        pointer.move(35, 10, at: 0.1)
        screen.settle()
        #expect(log.lines.last == "body 25.0")
        _ = pointer.host.cancelGestureInteractions()
        screen.settle()
        #expect(log.lines.last == "body 0.0")
    }

    private struct Pressed: View {
        @GestureState(reset: { last, _ in Pressed.resets.append(last) }) private var pressed: Bool? = nil
        nonisolated(unsafe) static var resets: [Bool?] = []
        let log: Log

        var body: some View {
            let _ = log.lines.append("\(pressed == true)")
            Color.blue.gesture(LongPressGesture(minimumDuration: 0.5)
                .updating($pressed) { value, state, _ in state = value }
                .onChanged { log.lines.append("changed \($0)") }
                .onEnded { log.lines.append("ended \($0)") })
        }
    }

    @Test func aPressIsTrueWhileItIsHeld() throws {
        let log = Log()
        Pressed.resets = []
        let (screen, pointer) = try pointer(Pressed(log: log))
        screen.settle()
        log.lines = []
        pointer.down(10, 10)
        screen.settle()
        #expect(log.lines == ["changed true", "true"])
        pointer.wait(0.6)
        screen.settle()
        #expect(log.lines == ["changed true", "true", "ended true", "false"])
        #expect(Pressed.resets == [true])
    }

    @Test func aSequenceGivesTheSecondGestureOnlyAfterTheFirst() throws {
        typealias Sequence = SequenceGesture<LongPressGesture, DragGesture>
        var changes: [String] = [], ends: [String] = []
        func name(_ value: Sequence.Value) -> String {
            switch value {
            case let .first(pressed): "first \(pressed)"
            case let .second(pressed, drag): "second \(pressed) \(drag.map { "\($0.translation.width)" } ?? "nil")"
            }
        }
        let gesture = LongPressGesture(minimumDuration: 0.5).sequenced(before: DragGesture(minimumDistance: 5))
            .onChanged { changes.append(name($0)) }.onEnded { ends.append(name($0)) }
        let (_, pointer) = try pointer(Color.blue.gesture(gesture))
        pointer.down(10, 10)
        #expect(changes == ["first true"])
        pointer.wait(0.6)
        #expect(changes == ["first true", "second true nil"])
        pointer.move(30, 10, at: 0.7)
        pointer.up(40, 10, at: 0.8)
        #expect(changes.contains("second true 20.0"))
        #expect(ends == ["second true 30.0"])

        // Moving before the press has lasted long enough ends it.
        changes = []; ends = []
        pointer.down(10, 10, at: 2)
        pointer.move(60, 10, at: 2.1)
        pointer.up(60, 10, at: 2.2)
        #expect(changes == ["first true"])
        #expect(ends.isEmpty)
    }

    @Test func aSequenceWaitsForThePointerToGoDownAgain() throws {
        var ends = 0
        let gesture = TapGesture().sequenced(before: TapGesture()).onEnded { _ in ends += 1 }
        let (_, pointer) = try pointer(Color.blue.gesture(gesture))
        pointer.down(10, 10)
        pointer.up(10, 10, at: 0.1)
        #expect(ends == 0)
        #expect(pointer.host.longPressDeadline == nil)
        pointer.down(20, 20, at: 1)
        pointer.up(20, 20, at: 1.1)
        #expect(ends == 1)
    }

    private struct DoubleTap: Gesture {
        let action: () -> Void
        var body: some Gesture { TapGesture(count: 2).onEnded { action() } }
    }

    @Test func aGestureMadeOfOthersIsRecognized() throws {
        var taps = 0
        let (_, pointer) = try pointer(Color.blue.gesture(DoubleTap { taps += 1 }))
        pointer.down(10, 10); pointer.up(10, 10, at: 0.1)
        #expect(taps == 0)
        pointer.down(10, 10, at: 0.2); pointer.up(10, 10, at: 0.3)
        #expect(taps == 1)
    }

    @Test func aGestureWithModifiersNeedsThemHeld() throws {
        var held: EventModifiers = [], events: [String] = []
        let (_, pointer) = try pointer(Color.blue
            .onTapGesture { events.append("tap") }
            .highPriorityGesture(TapGesture().modifiers(.command).onEnded { events.append("command tap") }))
        _setHeldModifiers { held }
        defer { _setHeldModifiers { [] } }
        pointer.down(10, 10); pointer.up(10, 10, at: 0.1)
        held = [.command, .shift]
        pointer.down(10, 10, at: 2); pointer.up(10, 10, at: 2.1)
        #expect(events == ["tap", "command tap"])
    }

    @Test func aDragKnowsHowFastItIsAndWhereItWouldEnd() throws {
        var last: DragGesture.Value?
        let (_, pointer) = try pointer(Color.blue.gesture(DragGesture(minimumDistance: 0).onChanged { last = $0 }))
        pointer.down(10, 10)
        pointer.move(20, 10, at: 0.05)
        pointer.move(30, 10, at: 0.1)
        let moving = try #require(last)
        #expect(abs(moving.velocity.width - 200) < 0.001)
        #expect(abs(moving.predictedEndLocation.x - 80) < 0.001)
        #expect(abs(moving.predictedEndTranslation.width - 70) < 0.001)
        // It stops before it is released.
        pointer.move(30, 10, at: 0.5)
        #expect(try #require(last).velocity == .zero)
    }

    @Test func aPinchKnowsWhereItBeganAndHowFastItIs() throws {
        var last: MagnifyGesture.Value?
        let screen = Screen(Color.blue.gesture(MagnifyGesture().onChanged { last = $0 }), width: 100, height: 200)
        let host = try #require(screen.hosting.graphHost)
        let point = LayoutPoint(x: 25, y: 100)
        host.send(trackpad: .magnification, at: point, delta: 0, phase: .began, time: 1)
        host.send(trackpad: .magnification, at: point, delta: 0.5, phase: .changed, time: 1.5)
        let value = try #require(last)
        #expect(value.magnification == 1.5)
        #expect(value.velocity == 1)
        #expect(value.startAnchor == UnitPoint(x: 0.25, y: 0.5))
        #expect(value.startLocation == CGPoint(x: 25, y: 100))
    }
}
#endif
