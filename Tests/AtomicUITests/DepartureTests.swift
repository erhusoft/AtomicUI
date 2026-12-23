#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private final class Clock { var now = 10.0 }

private final class Probe {
    var show: ((Bool) -> Void)?
    var count: (() -> Void)?
}

private struct Counter: View {
    let log: Log
    let probe: Probe
    @State private var count = 0

    var body: some View {
        probe.count = { count += 1 }
        return Text("count \(count)")
            .onAppear { log.events.append("in") }
            .onDisappear { log.events.append("out") }
    }
}

private struct Toggled<Content: View>: View {
    let probe: Probe
    let content: (Bool) -> Content
    @State private var isOn = true

    var body: some View {
        probe.show = { value in withAnimation(.linear(duration: 1)) { isOn = value } }
        return VStack { content(isOn) }
    }
}

/// What leaves with an animation is there until it is over, as in SwiftUI.
@MainActor @Suite(.serialized) struct DepartureTests {
    private let log = Log()
    private let probe = Probe()
    private let clock = Clock()

    private func screen<Content: View>(@ViewBuilder _ content: @escaping (Bool) -> Content) -> Screen<Toggled<Content>> {
        let screen = Screen(Toggled(probe: probe, content: content))
        screen.hosting.animationClock = { [clock] in clock.now }
        screen.settle()
        return screen
    }

    private func pass<Content: View>(_ time: Double, in screen: Screen<Content>) {
        clock.now += time
        screen.settle()
    }

    /// Shows or hides the view, whose animation starts now.
    private func show<Content: View>(_ isOn: Bool, in screen: Screen<Content>) {
        probe.show?(isOn)
        screen.settle()
    }

    /// How much of what is drawn is seen.
    private func opacity<Content: View>(in screen: Screen<Content>) -> Double {
        screen.hosting.presentedItems.reduce(1) { found, item in
            if case .beginOpacity(let value)? = item.content { value } else { found }
        }
    }

    @Test(arguments: [true, false]) func itGoesAwayOnceItIsNoLongerSeen(hasTransition: Bool) {
        let screen = screen { [log, probe] isOn in
            if isOn {
                Counter(log: log, probe: probe).transition(hasTransition ? .move(edge: .leading) : .opacity)
            }
        }
        show(false, in: screen)
        pass(0.5, in: screen)
        #expect(log.events == ["in"])
        pass(0.6, in: screen)
        #expect(log.events == ["in", "out"])
        #expect(screen.texts.isEmpty)
    }

    @Test func itGoesAwayAtOnceWithoutAnimation() {
        let screen = screen { [log, probe] isOn in
            if isOn { Counter(log: log, probe: probe).transition(.identity) }
        }
        show(false, in: screen)
        #expect(log.events == ["in", "out"])
    }

    @Test func aBranchThatComesBackInTimeIsStillTheSame() {
        let screen = screen { [log, probe] isOn in
            if isOn { Counter(log: log, probe: probe).transition(.opacity) }
        }
        probe.count?()
        pass(0, in: screen)
        show(false, in: screen)
        pass(0.25, in: screen)
        #expect(abs(opacity(in: screen) - 0.75) < 0.001)
        show(true, in: screen)
        // It goes on from how it was seen.
        #expect(abs(opacity(in: screen) - 0.75) < 0.001)
        #expect(screen.texts.map(\.string) == ["count 1"])
        pass(1.1, in: screen)
        #expect(opacity(in: screen) == 1)
        #expect(log.events == ["in"])

        // Too late, it is a new one.
        show(false, in: screen)
        pass(1.1, in: screen)
        show(true, in: screen)
        pass(1.1, in: screen)
        #expect(screen.texts.map(\.string) == ["count 0"])
        #expect(log.events == ["in", "out", "in"])
    }

    @Test func aRowThatComesBackInTimeIsStillTheSame() {
        let screen = screen { [log, probe] isOn in
            ForEach(isOn ? [1, 2] : [1], id: \.self) { index in
                if index == 1 { Text("first") } else { Counter(log: log, probe: probe) }
            }
        }
        probe.count?()
        pass(0, in: screen)
        show(false, in: screen)
        pass(0.25, in: screen)
        show(true, in: screen)
        pass(1.1, in: screen)
        #expect(screen.texts.map(\.string) == ["first", "count 1"])
        #expect(log.events == ["in"])
        show(false, in: screen)
        pass(1.1, in: screen)
        #expect(log.events == ["in", "out"])
    }

    @Test func whatHasLeftIsLetGoWhileOtherThingsLeave() {
        final class Kept {}
        struct Row: View {
            @State private var kept = Kept()
            let note: (Kept) -> Void
            var body: some View { note(kept); return Text("row") }
        }
        struct Queue: View {
            let probe: Probe
            let note: (Kept) -> Void
            @State private var first = 0
            var body: some View {
                probe.count = { withAnimation(.linear(duration: 1)) { first += 1 } }
                return VStack { ForEach(first..<(first + 3), id: \.self) { _ in Row(note: note) } }
            }
        }
        final class Weak { weak var value: Kept?; init(_ value: Kept) { self.value = value } }
        var rows: [Weak] = []
        let screen = Screen(Queue(probe: probe) { row in if !rows.contains(where: { $0.value === row }) { rows.append(Weak(row)) } })
        screen.hosting.animationClock = { [clock] in clock.now }
        // A row leaves before the last one is gone, all the time.
        for _ in 0..<20 {
            probe.count?()
            pass(0.6, in: screen)
        }
        #expect(rows.count == 23)
        #expect(rows.filter { $0.value != nil }.count <= 6)
    }

    @Test func whatIsWrittenInAnotherTransactionIsAnimatedFromThere() {
        struct Moving: View {
            let probe: Probe
            @State private var x = 0.0
            var body: some View {
                probe.count = {
                    x = 100
                    withAnimation(.linear(duration: 1)) { x = 200 }
                }
                return Color.red.frame(width: 10, height: 10).offset(x: x).frame(width: 240, alignment: .leading)
            }
        }
        let screen = Screen(Moving(probe: probe))
        screen.hosting.animationClock = { [clock] in clock.now }
        screen.settle()
        func left() -> Double {
            screen.hosting.presentedItems.first { if case .fillRect? = $0.content { true } else { false } }
                .map { Double($0.frame.x) } ?? -1
        }
        probe.count?()
        pass(0, in: screen)
        #expect(abs(left() - 100) < 0.001)
        pass(0.5, in: screen)
        #expect(abs(left() - 150) < 0.001)
        pass(0.6, in: screen)
        #expect(left() == 200)
    }
}
#endif
