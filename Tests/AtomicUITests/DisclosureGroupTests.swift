#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private struct OnItsOwn: View {
    let log: Log

    var body: some View {
        VStack(alignment: .leading) {
            DisclosureGroup("Options") {
                Text("first")
                Button("second") { log.events.append("second") }
            }
            Text("after")
        }
    }
}

private struct Bound: View {
    let log: Log
    @State private var open = false

    var body: some View {
        VStack {
            Button("toggle") { open.toggle() }
            DisclosureGroup(isExpanded: Binding(get: { open }, set: { open = $0; log.events.append("\($0)") })) {
                Text("detail")
            } label: {
                Text("Header")
            }
        }
    }
}

@MainActor @Suite(.serialized) struct DisclosureGroupTests {
    private func place<V: View>(_ string: String, in screen: Screen<V>) -> CGPoint? {
        screen.texts.first { $0.string == string }.map { CGPoint(x: $0.x, y: $0.y) }
    }

    @Test func itStartsClosedAndItsLabelOpensAndClosesIt() throws {
        let log = Log()
        let screen = Screen(OnItsOwn(log: log), width: 200, height: 200)
        #expect(place("first", in: screen) == nil)
        let closed = try #require(place("after", in: screen))
        try screen.click("Options")
        screen.settle()
        let label = try #require(place("Options", in: screen))
        let first = try #require(place("first", in: screen))
        #expect(first.y > label.y && first.x > 0)
        #expect(try #require(place("after", in: screen)).y > first.y)
        try screen.click("second")
        #expect(log.events == ["second"])
        try screen.click("Options")
        screen.settle()
        #expect(place("first", in: screen) == nil)
        #expect(try #require(place("after", in: screen)).y == closed.y)
    }

    @Test func theTriangleOpensItToo() throws {
        let screen = Screen(OnItsOwn(log: Log()), width: 200, height: 200)
        let label = try #require(place("Options", in: screen))
        screen.click(x: label.x - 12, y: label.y + 8)
        screen.settle()
        #expect(place("first", in: screen) != nil)
    }

    @Test func aBindingIsWrittenAndFollowed() throws {
        let log = Log()
        let screen = Screen(Bound(log: log), width: 200, height: 200)
        try screen.click("Header")
        screen.settle()
        #expect(log.events == ["true"] && place("detail", in: screen) != nil)
        try screen.click("toggle")
        screen.settle()
        #expect(place("detail", in: screen) == nil)
        try screen.click("toggle")
        screen.settle()
        #expect(log.events == ["true"] && place("detail", in: screen) != nil)
    }
}
#endif
