#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
    var places: [HoverPhase] = []
}

private struct Hovering: View {
    let log: Log
    @State private var over = false
    @State private var removed = false
    @State private var sheet = false

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 10) {
                Text(over ? "over" : "away")
                    .onHover { over = $0; log.events.append("text \($0)") }
                Text("sibling")
            }
            .onHover { log.events.append("group \($0)") }
            Text("tracked")
                .onContinuousHover { log.places.append($0) }
            if !removed {
                Text("fleeting")
                    .onHover { inside in
                        log.events.append("fleeting \(inside)")
                        if inside { removed = true }
                    }
            }
            Text("off")
                .onHover { log.events.append("off \($0)") }
                .disabled(true)
            Button("sheet") { sheet = true }
                .sheet(isPresented: $sheet) { Text("shown") }
        }
    }
}

private struct Shrinking: View {
    let log: Log
    @State private var over = false

    var body: some View {
        Text(over ? "x" : "a much longer label")
            .onHover { over = $0; log.events.append("\($0)") }
    }
}

private struct Rows: View {
    let log: Log

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(1...30, id: \.self) { row in
                    Text("row \(row)")
                        .frame(height: 20)
                        .onHover { if $0 { log.events.append("row \(row)") } }
                }
            }
        }
    }
}

@MainActor @Suite(.serialized) struct HoverTests {
    private func move<V: View>(_ screen: Screen<V>, x: Double, y: Double, exit: Bool = false) throws {
        let location = screen.hosting.convert(NSPoint(x: x, y: y), to: nil)
        let event = try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: location, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: 0, pressure: 0))
        if exit { screen.hosting.mouseExited(with: event) } else { screen.hosting.mouseMoved(with: event) }
        screen.settle()
    }

    private func move<V: View>(_ screen: Screen<V>, to string: String, dx: Double = 10) throws {
        let text = try #require(screen.texts.last { $0.string == string })
        try move(screen, x: text.x + dx, y: text.y + 2)
    }

    @Test func enteringAndLeavingAreToldOnce() throws {
        let log = Log()
        let screen = Screen(Hovering(log: log), width: 240, height: 260)
        try move(screen, to: "away")
        #expect(screen.strings.contains("over"))
        try move(screen, to: "over", dx: 12)
        #expect(log.events.sorted() == ["group true", "text true"])
        try move(screen, to: "sibling")
        #expect(screen.strings.contains("away"))
        #expect(log.events.dropFirst(2) == ["text false"])
        try move(screen, x: 0, y: 0, exit: true)
        #expect(log.events.last == "group false" && log.events.count == 4)
    }

    @Test func theContinuousFormReportsWhereThePointerIs() throws {
        let log = Log()
        let screen = Screen(Hovering(log: log), width: 240, height: 260)
        try move(screen, to: "tracked", dx: 2)
        try move(screen, to: "tracked", dx: 7)
        try move(screen, to: "sibling")
        #expect(log.places.count == 3)
        #expect(log.places.first == .active(CGPoint(x: 2, y: 2)))
        #expect(log.places.dropFirst().first == .active(CGPoint(x: 7, y: 2)))
        #expect(log.places.last == .ended)
    }

    @Test func aViewThatGoesAwayIsLeft() throws {
        let log = Log()
        let screen = Screen(Hovering(log: log), width: 240, height: 260)
        try move(screen, to: "fleeting")
        #expect(!screen.strings.contains("fleeting"))
        #expect(log.events.filter { $0.hasPrefix("fleeting") } == ["fleeting true", "fleeting false"])
    }

    /// As in SwiftUI of macOS 15.8.3, where the pointer goes on to what is behind [O: AtomicUI/Probes, `hits`].
    @Test func disabledViewsDoNotHearOfThePointer() throws {
        let log = Log()
        let screen = Screen(Hovering(log: log), width: 240, height: 260)
        try move(screen, to: "off")
        #expect(!log.events.contains { $0.hasPrefix("off") })
    }

    @Test func aSheetTakesThePointerFromWhatIsBehind() throws {
        let log = Log()
        let screen = Screen(Hovering(log: log), width: 240, height: 260)
        try move(screen, to: "sibling")
        let button = try #require(screen.texts.last { $0.string == "sheet" })
        screen.click(x: button.x + 2, y: button.y + 2)
        #expect(screen.strings.contains("shown"))
        #expect(log.events == ["group true", "group false"])
    }

    @Test func aViewThatShrinksFromUnderThePointerDoesNotFlickerForEver() throws {
        let log = Log()
        let screen = Screen(Shrinking(log: log))
        try move(screen, to: "a much longer label")
        for _ in 0..<5 { screen.settle() }
        #expect(log.events.count <= 6)
        // Moving again is heard as before.
        try move(screen, x: 0, y: 0)
        let before = log.events.count
        try move(screen, x: 120, y: 100)
        #expect(log.events.count > before)
    }

    @Test func theViewAsksToHearOfThePointer() throws {
        let screen = Screen(Shrinking(log: Log()))
        screen.hosting.updateTrackingAreas()
        screen.hosting.updateTrackingAreas()
        let areas = screen.hosting.trackingAreas.filter { $0.owner === screen.hosting }
        #expect(areas.count == 1)
        #expect(areas.first?.options.contains([.mouseMoved, .mouseEnteredAndExited]) == true)
    }

    @Test func scrollingBringsOtherViewsUnderThePointer() throws {
        let log = Log()
        let screen = Screen(Rows(log: log), width: 200, height: 100)
        try move(screen, x: 100, y: 10)
        screen.scroll(y: -100, at: (100, 10))
        screen.settle()
        #expect(log.events == ["row 1", "row 6"])
    }
}
#endif
