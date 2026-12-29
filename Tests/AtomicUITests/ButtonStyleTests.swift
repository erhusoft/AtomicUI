#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private struct Shouting: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        VStack {
            Text("styled")
            configuration.label
        }
    }
}

private struct Telling: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        VStack {
            Text(configuration.isPressed ? "down" : "up")
            configuration.label
        }
    }
}

private struct Held: View {
    let log: Log
    @State private var removed = false

    var body: some View {
        VStack(spacing: 10) {
            Button("hold") { log.events.append("hold") }
                .buttonStyle(Telling())
            Button("off") { log.events.append("off") }
                .buttonStyle(Telling())
                .disabled(true)
        }
    }
}

private struct Styles: View {
    let log: Log

    var body: some View {
        VStack(spacing: 10) {
            Button("default") { log.events.append("default") }
            Button("plain") { log.events.append("plain") }
                .buttonStyle(.plain)
            Button("prominent") { log.events.append("prominent") }
                .buttonStyle(.borderedProminent)
            VStack {
                Button("own") { log.events.append("own") }
            }
            .buttonStyle(Shouting())
        }
    }
}

@MainActor @Suite(.serialized) struct ButtonStyleTests {
    /// The boxes drawn around a text: their left and top edges are before it, and they are not the whole window.
    private func boxes<V: View>(around string: String, in screen: Screen<V>) throws -> [CGRect] {
        let text = try #require(screen.texts.first { $0.string == string })
        return screen.hosting.presentedItems.compactMap { item in
            switch item.content {
            case .hitRegion?, .text?, nil:
                return nil
            default:
                let box = CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
                let isAround = box.contains(CGPoint(x: text.x + 1, y: text.y + 1)) && box.minX < text.x && box.height < 40
                return isAround ? box : nil
            }
        }
    }

    private func send(_ event: PointerEvent, to screen: Screen<Held>) {
        _ = screen.hosting.graphHost?.send(event)
        screen.settle()
    }

    private func point(of string: String, in screen: Screen<Held>) throws -> LayoutPoint {
        let text = try #require(screen.texts.first { $0.string == string })
        return LayoutPoint(x: text.x + 1, y: text.y + 1)
    }

    @Test func aButtonIsPressedWhileThePointerIsHeldOverIt() throws {
        let log = Log()
        let screen = Screen(Held(log: log), width: 240, height: 240)
        let inside = try point(of: "hold", in: screen)
        let outside = LayoutPoint(x: 1, y: 1)

        send(.down(inside, time: 0), to: screen)
        #expect(screen.strings.contains("down"))
        send(.move(outside, time: 0.1), to: screen)
        #expect(!screen.strings.contains("down"))
        send(.move(inside, time: 0.2), to: screen)
        #expect(screen.strings.contains("down"))
        send(.up(inside, time: 0.3), to: screen)
        #expect(!screen.strings.contains("down"))
        #expect(log.events == ["hold"])
    }

    @Test func releasingOutsideLeavesTheButtonAsItWas() throws {
        let log = Log()
        let screen = Screen(Held(log: log), width: 240, height: 240)
        send(.down(try point(of: "hold", in: screen), time: 0), to: screen)
        send(.up(LayoutPoint(x: 1, y: 1), time: 0.1), to: screen)
        #expect(!screen.strings.contains("down"))
        #expect(log.events.isEmpty)
    }

    @Test func aPressThatLosesItsReleaseEndsWithTheNextOne() throws {
        let screen = Screen(Held(log: Log()), width: 240, height: 240)
        send(.down(try point(of: "hold", in: screen), time: 0), to: screen)
        send(.down(LayoutPoint(x: 1, y: 1), time: 1), to: screen)
        #expect(!screen.strings.contains("down"))
    }

    @Test func aDisabledButtonIsNotPressed() throws {
        let screen = Screen(Held(log: Log()), width: 240, height: 240)
        send(.down(try point(of: "off", in: screen), time: 0), to: screen)
        #expect(!screen.strings.contains("down"))
    }

    @Test func aButtonHasAFrameUnlessItsStyleSaysOtherwise() throws {
        let screen = Screen(Styles(log: Log()), width: 240, height: 240)
        #expect(try !boxes(around: "default", in: screen).isEmpty)
        #expect(try boxes(around: "plain", in: screen).isEmpty)
        #expect(try !boxes(around: "prominent", in: screen).isEmpty)
    }

    @Test func aStyleOfItsOwnDrawsTheButton() throws {
        let log = Log()
        let screen = Screen(Styles(log: log), width: 240, height: 240)
        #expect(screen.strings.contains("styled"))
        try screen.click("styled")
        #expect(log.events == ["own"])
    }

    @Test func theWholeFrameOfAButtonPressesIt() throws {
        let log = Log()
        let screen = Screen(Styles(log: log), width: 240, height: 240)
        let box = try #require(try boxes(around: "default", in: screen).first)
        screen.click(x: box.minX + 2, y: box.minY + 2)
        #expect(log.events == ["default"])
    }

    @Test func changingOnlyButtonActionDoesNotReevaluateStyleOrLabel() throws {
        final class Counter: @unchecked Sendable {
            var styleEvaluations = 0
            var labelEvaluations = 0
            var firedValues: [Int] = []
        }

        struct CountingStyle: ButtonStyle {
            let counter: Counter
            func makeBody(configuration: ButtonStyleConfiguration) -> some View {
                counter.styleEvaluations += 1
                return configuration.label
            }
        }

        struct CountingLabel: View {
            let title: String
            let counter: Counter
            var body: some View {
                counter.labelEvaluations += 1
                return Text(title)
            }
        }

        struct Host: View {
            let tick: Int
            let counter: Counter
            var body: some View {
                VStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { index in
                        Button {
                            counter.firedValues.append(tick * 10 + index)
                        } label: {
                            CountingLabel(title: "Row \(index)", counter: counter)
                        }
                        .buttonStyle(CountingStyle(counter: counter))
                    }
                }
            }
        }

        let counter = Counter()
        let screen = Screen(Host(tick: 1, counter: counter), width: 240, height: 240)
        // Warm up the first graph comparison for `_ButtonVisual<CountingLabel>`.
        screen.hosting.rootView = Host(tick: 2, counter: counter)
        screen.settle()
        let settledStyle = counter.styleEvaluations
        let settledLabel = counter.labelEvaluations

        for nextTick in 3...7 {
            screen.hosting.rootView = Host(tick: nextTick, counter: counter)
            screen.settle()
        }

        // Updating only the captured closure value must not re-evaluate button styles or labels.
        #expect(counter.styleEvaluations == settledStyle)
        #expect(counter.labelEvaluations == settledLabel)

        // Clicking must still invoke the latest captured action closure (tick == 7, index == 2).
        try screen.click("Row 2")
        #expect(counter.firedValues == [72])
    }
}
#endif
