#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// How the content of a scroll view goes past its ends, with what SwiftUI does in the same movements.
@MainActor @Suite(.serialized) struct ScrollBounceTests {
    /// A view of 200 by 200 with a clock of its own, to which the trackpad speaks.
    @MainActor private final class Pad<Content: View> {
        let screen: Screen<Content>
        var time = 100.0
        init(_ view: Content) {
            screen = Screen(view, width: 200, height: 200)
            screen.hosting.animationClock = { [unowned self] in time }
            pass(0)
        }
        func send(_ dx: Double, _ dy: Double, _ phase: _ScrollWheelPhase) {
            _ = screen.hosting.graphHost?.send(scrollAt: LayoutPoint(x: 100, y: 100), deltaX: dx, deltaY: dy, phase: phase, time: time)
            screen.settle()
        }
        /// Moves the fingers `count` times by `step`, as many times per second as a trackpad says it.
        func drag(_ step: Double, _ count: Int, across: Bool = false, phase: _ScrollWheelPhase = .active) {
            for _ in 0..<count {
                pass(1.0 / 60)
                send(across ? step : 0, across ? 0 : step, phase)
            }
        }
        func pass(_ seconds: Double) {
            time += seconds
            screen.settle()
        }
    }
    private final class Log { var y = 0.0, x = 0.0, outer = 0.0, phases: [ScrollPhase] = [] }

    private func page(_ log: Log, _ axes: Axis.Set = .vertical, length: Double = 600, bounce: ScrollBounceBehavior = .automatic) -> some View {
        ScrollView(axes) { Color.red.frame(width: axes == .vertical ? 100 : length, height: axes == .horizontal ? 100 : length) }
            .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { (log.x, log.y) = ($1.x, $1.y) }
            .onScrollPhaseChange { if $0 != $1 { log.phases.append($1) } }
            .scrollBounceBehavior(bounce, axes: [.horizontal, .vertical])
    }

    @Test func theContentFollowsTheFingersLittleAndGoesBack() {
        let log = Log(), pad = Pad(page(log))
        pad.drag(10, 20)
        #expect(log.y == -10)
        // It stays for as long as the fingers do.
        pad.pass(1)
        #expect(log.y == -10)
        pad.send(0, 0, .ended)
        pad.pass(0.05)
        #expect(log.y == -5)
        pad.pass(0.4)
        #expect(log.y == 0 && log.phases == [.interacting, .idle])
        #expect(pad.screen.hosting.graphHost?.isMoving == false)
    }

    @Test func theFingersBringItBackBeforeItScrolls() {
        let log = Log(), pad = Pad(page(log))
        pad.drag(10, 8)
        #expect(log.y == -4)
        pad.drag(-10, 8)
        #expect(log.y == 0)
        pad.drag(-10, 3)
        #expect(log.y == 30)
    }

    @Test func shortContentGoesPastItsEndsBothWays() {
        let log = Log(), pad = Pad(page(log, length: 100))
        pad.drag(-10, 20)
        #expect(log.y == 10)
        // Not along the axis that does not scroll.
        pad.drag(10, 20, across: true)
        #expect(log.x == 0)
    }

    @Test(arguments: [100.0, 600]) func basedOnSizeStopsAtTheEnds(length: Double) {
        let log = Log(), pad = Pad(page(log, length: length, bounce: .basedOnSize))
        pad.drag(10, 20)
        #expect(log.y == 0)
        pad.send(0, 0, .ended)
        #expect(log.y == 0)
    }

    @Test func aThrowGoesPastTheEndOnceAndWhatIsLeftOfItIsIgnored() {
        let log = Log(), pad = Pad(page(log))
        pad.drag(-20, 4)
        pad.send(0, 0, .ended)
        #expect(log.y == 80)
        pad.drag(20, 4, phase: .momentum)
        #expect(log.y == 0)
        var least = 0.0
        for _ in 0..<60 {
            pad.drag(18, 1, phase: .momentum)
            least = min(least, log.y)
        }
        // 1200 points per second.
        #expect(least < -8 && least > -13 && log.y == 0)
        pad.send(0, 0, .momentumEnded)
        #expect(log.phases == [.interacting, .decelerating, .idle])
        pad.drag(-10, 3)
        #expect(log.y == 30)
    }

    @Test func onlyTheOutermostGoesPastItsEnd() {
        let log = Log()
        let pad = Pad(ScrollView {
            page(log).frame(height: 200)
            Color.green.frame(height: 600)
        }.onScrollGeometryChange(for: Double.self) { $0.contentOffset.y } action: { log.outer = $1 })
        pad.drag(10, 20)
        #expect(log.y == 0 && log.outer == -10)
        // One around it that scrolls the other way does not count.
        let inner = Log(), across = Pad(ScrollView(.horizontal) { page(inner).frame(width: 200, height: 200) })
        across.drag(10, 20)
        #expect(inner.y == -10)
    }

    @Test func aWheelDoesNotPullAndRestsAfterAWhile() {
        let log = Log(), pad = Pad(page(log))
        pad.send(0, 30, .lines)
        #expect(log.y == 0)
        pad.send(0, -30, .lines)
        #expect(log.y == 30 && log.phases == [.interacting])
        pad.pass(0.12)
        pad.pass(0.12)
        #expect(log.phases == [.interacting, .decelerating, .idle])
    }

    @Test func aLineOfAWheelIsARowOfAList() throws {
        let pad = Pad(List(0..<40) { Text("row \($0)") })
        func place() throws -> Double { try #require(pad.screen.texts.first { $0.string == "row 5" }).y }
        let before = try place()
        pad.send(0, -_ScrollSettings.wheelLine, .lines)
        #expect(try before - place() == 24)
    }

    // MARK: - Text editors

    private func editor(_ lines: Int) -> some View {
        TextEditor(text: .constant((0..<lines).map { "row \($0)" }.joined(separator: "\n")))
    }

    /// Where the first line of an editor is.
    private func top<V: View>(_ pad: Pad<V>) -> Double? { pad.screen.texts.first { $0.string == "row 0" }?.y }

    @Test(arguments: [3, 60]) func aTextEditorGoesPastItsEndsToo(lines: Int) throws {
        let pad = Pad(editor(lines))
        let start = try #require(top(pad))
        pad.drag(10, 20)
        #expect(top(pad) == start + 10)
        pad.pass(1)
        pad.send(0, 0, .ended)
        pad.pass(0.05)
        #expect(top(pad) == start + 5)
        pad.pass(0.4)
        #expect(top(pad) == start)
        #expect(pad.screen.hosting.graphHost?.isMoving == false)
    }

    @Test func aTextEditorIsBroughtBackBeforeItScrolls() throws {
        let pad = Pad(editor(60))
        let start = try #require(top(pad))
        pad.drag(10, 8)
        #expect(top(pad) == start + 4)
        pad.drag(-10, 8)
        #expect(top(pad) == start)
        pad.drag(-1, 5)
        #expect(top(pad) == start - 5)
    }

    @Test func aTextEditorHearsWhetherItBouncesOrScrolls() throws {
        let sized = Pad(editor(60).scrollBounceBehavior(.basedOnSize))
        let start = try #require(top(sized))
        sized.drag(10, 20)
        #expect(top(sized) == start)
        sized.drag(-1, 5)
        #expect(top(sized) == start - 5)
        let off = Pad(editor(60).scrollDisabled(true))
        off.drag(10, 20)
        off.drag(-1, 5)
        #expect(top(off) == start)
    }
}
#endif
