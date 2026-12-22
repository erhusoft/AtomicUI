#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Seen {
    var appeared: [Int] = []
    var gone: [Int] = []
    var text = "hello"
}

private struct Rows: View {
    enum Kind { case stack, conditional, header, grid, group }
    let seen: Seen
    var kind = Kind.stack
    @FocusState private var focused: Bool

    private func row(_ index: Int) -> some View {
        Text("row \(index)").frame(height: 20)
            .onAppear { seen.appeared.append(index) }
            .onDisappear { seen.gone.append(index) }
    }

    @ViewBuilder private var rows: some View {
        switch kind {
        case .stack:
            LazyVStack(spacing: 0) { ForEach(0..<200, id: \.self) { row($0) } }
        case .conditional:
            LazyVStack(spacing: 0) {
                if seen.text == "hello" { ForEach(0..<200, id: \.self) { row($0) } }
            }
        case .header:
            LazyVStack(spacing: 0) {
                Text("top")
                ForEach(0..<200, id: \.self) { row($0) }
            }
        case .group:
            LazyVStack(spacing: 0) { VStack(spacing: 0) { ForEach(0..<200, id: \.self) { row($0) } } }
        case .grid:
            LazyVGrid(columns: [GridItem(.flexible())], spacing: 0) { ForEach(0..<200, id: \.self) { row($0) } }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                Button("jump") { proxy.scrollTo(150, anchor: .top) }
                Button("glide") { withAnimation(.linear(duration: 1)) { proxy.scrollTo(150, anchor: .top) } }
                ScrollView { rows }.frame(height: 100)
            }
        }
    }
}

private struct FieldRows: View {
    @State private var text = ""
    var body: some View {
        VStack(spacing: 0) {
            Text("typed \(text)")
            ScrollView {
                LazyVStack(spacing: 0) {
                    TextField("name", text: $text).frame(height: 20)
                    ForEach(0..<200, id: \.self) { Text("row \($0)").frame(height: 20) }
                }
            }
            .frame(height: 100)
        }
    }
}

/// The rows of a lazy stack far from what its scroll view shows are measured but not drawn.
@MainActor @Suite(.serialized) struct LazyDrawingTests {
    private final class Clock { var now = 10.0 }

    private func screen(_ kind: Rows.Kind = .stack, _ seen: Seen = Seen(), clock: Clock = Clock()) -> Screen<Rows> {
        let screen = Screen(Rows(seen: seen, kind: kind), width: 200, height: 160)
        screen.hosting.animationClock = { clock.now }
        screen.settle()
        return screen
    }

    private func drawnRows(_ screen: Screen<Rows>) -> Int {
        screen.hosting.presentedItems.count {
            if case .text(let string, _, _, _, _, _, _, _, _)? = $0.content { string.hasPrefix("row ") } else { false }
        }
    }

    @Test(arguments: [Rows.Kind.stack, .conditional, .header, .grid]) private func onlyTheRowsNearbyAreDrawn(_ kind: Rows.Kind) {
        let seen = Seen()
        let screen = screen(kind, seen)
        #expect(screen.strings.contains("row 0"))
        #expect(drawnRows(screen) < 20)
        #expect(seen.appeared.count < 20 && seen.gone.isEmpty)
        // The content is as long as all of its rows.
        screen.scroll(y: -100_000)
        screen.settle()
        #expect(screen.strings.contains("row 199") && !screen.strings.contains("row 0"))
        #expect(seen.appeared.contains(199) && !seen.appeared.contains(100) && seen.gone.contains(0))
    }

    /// Measured in SwiftUI.
    @Test func aStackInsideALazyOneAppearsWhole() {
        let seen = Seen()
        _ = screen(.group, seen)
        #expect(seen.appeared.count == 200)
    }

    @Test(arguments: [Rows.Kind.stack, .grid]) private func scrollToFindsARowThatIsNotDrawn(_ kind: Rows.Kind) throws {
        let screen = screen(kind)
        let first = try #require(screen.texts.first { $0.string == "row 0" }).y
        try screen.click("jump")
        #expect(abs(try #require(screen.texts.first { $0.string == "row 150" }).y - first) < 1)
    }

    @Test func withAnimationTheRowsOnTheWayAreSeen() throws {
        let clock = Clock(), seen = Seen()
        let screen = screen(.stack, seen, clock: clock)
        let first = try #require(screen.texts.first { $0.string == "row 0" }).y
        try screen.click("glide")
        clock.now += 0.5
        screen.settle()
        #expect(screen.strings.contains("row 75") && !screen.strings.contains("row 150"))
        clock.now += 1
        screen.settle()
        #expect(abs(try #require(screen.texts.first { $0.string == "row 150" }).y - first) < 1)
        // Those that passed by appeared and went, as in SwiftUI, and the drawing is short again.
        #expect(seen.gone.contains(75) && seen.appeared.contains(150) && !seen.gone.contains(150))
        #expect(drawnRows(screen) < 20)
    }

    @Test func aFieldThatScrollsAwayKeepsTheKeyboard() throws {
        let screen = Screen(FieldRows(), width: 200, height: 160)
        let field = try #require(screen.hosting.presentedItems.first {
            if case .hitRegion(let region)? = $0.content { region.kind == .textInput } else { false }
        })
        screen.click(x: field.frame.x + 5, y: field.frame.y + 5)
        #expect(screen.hosting.graphHost?.hasFocusedView == true)
        screen.scroll(y: -2_000)
        screen.settle()
        #expect(!screen.strings.contains("row 0"))
        #expect(screen.hosting.graphHost?.hasFocusedView == true)
        screen.scroll(y: 10_000)
        screen.settle()
        _ = screen.hosting.graphHost?.send(.insert("x"))
        screen.settle()
        #expect(screen.strings.contains("typed x"))
    }
}
#endif
