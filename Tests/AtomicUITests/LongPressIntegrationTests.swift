#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@Suite("Long press integration") @MainActor
struct LongPressIntegrationTests {
    @Test func recognizesOnlyOnceWhileHeld() throws {
        var count = 0
        let screen = Screen(Text("Hold").onLongPressGesture { count += 1 })
        let text = try #require(screen.texts.first)
        let point = LayoutPoint(x: text.x + 2, y: text.y + 2)
        screen.hosting.graphHost?.send(.down(point, time: 0))
        screen.hosting.graphHost?.send(.move(point, time: 0.6))
        #expect(count == 1)
        screen.hosting.graphHost?.send(.move(point, time: 1))
        screen.hosting.graphHost?.send(.up(point, time: 1.1))
        #expect(count == 1)
    }

    @Test func stationaryDeadlineAndPressing() throws {
        var events: [String] = []
        let screen = Screen(Text("Hold").onLongPressGesture(minimumDuration: 0.5, pressing: {
            events.append($0 ? "down" : "finished")
        }, perform: { events.append("action") }))
        var now = 10.0
        screen.hosting.animationClock = { now }
        let text = try #require(screen.texts.first)
        let point = LayoutPoint(x: text.x + 2, y: text.y + 2)
        let host = try #require(screen.hosting.graphHost)
        host.send(.down(point, time: now))
        screen.settle()
        #expect(events == ["down"])
        #expect(host.longPressDeadline == 10.5)
        now = 10.49
        screen.settle()
        #expect(events == ["down"])
        now = 10.5
        screen.settle()
        #expect(events == ["down", "finished", "action"])
        #expect(host.longPressDeadline == nil)
        host.send(.up(point, time: 11))
        #expect(events.count == 3)
    }

    @Test func cancellationNotifiesAndDoesNotRestart() throws {
        var events: [Bool] = []
        var count = 0
        let screen = Screen(Text("Hold").onLongPressGesture(pressing: { events.append($0) }, perform: { count += 1 }))
        let text = try #require(screen.texts.first)
        let point = LayoutPoint(x: text.x + 2, y: text.y + 2)
        let host = try #require(screen.hosting.graphHost)
        host.send(.down(point, time: 0))
        host.send(.move(LayoutPoint(x: point.x + 11, y: point.y), time: 0.1))
        host.advanceLongPress(at: 1)
        host.send(.up(point, time: 2))
        #expect(events == [true, false])
        #expect(count == 0)
        host.send(.down(point, time: 3))
        host.cancelLongPress()
        host.advanceLongPress(at: 4)
        #expect(events == [true, false, true, false])
        #expect(count == 0)
    }

    @Test func nativeTimerRecognizesWithoutPointerMovement() async throws {
        var count = 0
        let screen = Screen(Text("Hold").onLongPressGesture(minimumDuration: 0.02) { count += 1 })
        let text = try #require(screen.texts.first)
        let host = try #require(screen.hosting.graphHost)
        host.send(.down(LayoutPoint(x: text.x + 2, y: text.y + 2), time: ProcessInfo.processInfo.systemUptime))
        screen.settle()
        for _ in 0..<100 {
            if count > 0 { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(count == 1)
        #expect(host.longPressDeadline == nil)
    }

    @Test func losingWindowFocusCancelsPendingPress() throws {
        var count = 0
        var pressing: [Bool] = []
        let screen = Screen(Text("Hold").onLongPressGesture(pressing: { pressing.append($0) }, perform: { count += 1 }))
        screen.hosting.animationClock = { 0 }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 200),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = screen.hosting
        screen.settle()
        let text = try #require(screen.texts.first)
        let host = try #require(screen.hosting.graphHost)
        host.send(.down(LayoutPoint(x: text.x + 2, y: text.y + 2), time: 0))
        screen.settle()
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        host.advanceLongPress(at: 1)
        #expect(count == 0)
        #expect(pressing == [true, false])
        window.contentView = nil
    }

    @Test func rejectsEarlyReleaseAndExcessiveMovement() throws {
        var count = 0
        let screen = Screen(Text("Hold").onLongPressGesture { count += 1 })
        let text = try #require(screen.texts.first)
        let point = LayoutPoint(x: text.x + 2, y: text.y + 2)
        let host = try #require(screen.hosting.graphHost)
        host.send(.down(point, time: 0))
        host.send(.up(point, time: 0.1))
        host.send(.down(point, time: 1))
        host.send(.move(LayoutPoint(x: point.x + 11, y: point.y), time: 1.1))
        host.send(.move(point, time: 2))
        host.send(.up(point, time: 3))
        #expect(count == 0)
    }
}
#endif
