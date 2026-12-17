#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Jumps: View {
    @State var count = 40

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 2) {
                HStack {
                    Button("near") { proxy.scrollTo(25) }
                    Button("top") { proxy.scrollTo(25, anchor: .top) }
                    Button("mid") { proxy.scrollTo(25, anchor: .center) }
                    Button("gone") { proxy.scrollTo(99) }
                    Button("add") {
                        count += 1
                        proxy.scrollTo(count)
                    }
                    Button("end") { proxy.scrollTo("end") }
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(1...count), id: \.self) { row in
                            Text("row \(row)").frame(height: 20)
                        }
                        Text("last").frame(height: 20).id("end")
                    }
                }
                .frame(height: 100)
            }
        }
    }
}

private struct Appearing: View {
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                ForEach(1...30, id: \.self) { Text("row \($0)").frame(height: 20) }
            }
            .onAppear { proxy.scrollTo(30) }
        }
    }
}

private struct Two: View {
    var body: some View {
        VStack {
            ForEach(["left", "right"], id: \.self) { side in
                ScrollViewReader { proxy in
                    VStack {
                        Button("move \(side)") { proxy.scrollTo(20, anchor: .top) }
                        ScrollView {
                            ForEach(1...30, id: \.self) { Text("\(side) \($0)").frame(height: 20) }
                        }
                        .frame(height: 40)
                    }
                }
            }
        }
    }
}

private struct Chosen: View {
    @State private var choice: Int?

    var body: some View {
        ScrollViewReader { proxy in
            VStack {
                Button("jump") { proxy.scrollTo(30, anchor: .top) }
                List(1...40, id: \.self, selection: $choice) { Text("item \($0)") }
            }
        }
    }
}

private struct Counter: View {
    @State private var taps = 0

    var body: some View {
        Button("taps \(taps)") { taps += 1 }
    }
}

private struct Renewed: View {
    @State private var version = 0

    var body: some View {
        VStack {
            Counter().id(version)
            Button("renew") { version += 1 }
        }
    }
}

private struct Filling: View {
    let identified: Bool

    var body: some View {
        VStack {
            if identified {
                field.id(1)
            } else {
                field
            }
        }
    }

    private var field: some View {
        HStack {
            Text("left")
            Spacer()
            Text("right")
        }
    }
}

@MainActor @Suite(.serialized) struct ScrollToTests {
    private func y<V: View>(_ string: String, in screen: Screen<V>) -> Double? {
        screen.texts.first { $0.string == string }?.y
    }

    @Test func scrollingAsLittleAsNeededShowsTheRowAtTheNearEdge() throws {
        let screen = Screen(Jumps(), width: 320, height: 200)
        let top = try #require(y("row 1", in: screen))
        try screen.click("near")
        let row = try #require(y("row 25", in: screen))
        #expect(abs(row - (top + 80)) < 0.5)
        try screen.click("near")
        #expect(y("row 25", in: screen) == row)
    }

    @Test func anAnchorSaysWhereTheRowGoes() throws {
        let screen = Screen(Jumps(), width: 320, height: 200)
        let top = try #require(y("row 1", in: screen))
        try screen.click("top")
        #expect(abs(try #require(y("row 25", in: screen)) - top) < 0.5)
        try screen.click("mid")
        #expect(abs(try #require(y("row 25", in: screen)) - (top + 40)) < 0.5)
        try screen.click("gone")
        #expect(abs(try #require(y("row 25", in: screen)) - (top + 40)) < 0.5)
    }

    @Test func aRowAddedByTheSameActionCanBeScrolledTo() throws {
        let screen = Screen(Jumps(), width: 320, height: 200)
        try screen.click("add")
        #expect(screen.strings.contains("row 41"))
        try screen.click("end")
        #expect(screen.strings.contains("last"))
    }

    @Test func aViewCanScrollAsItAppears() {
        let screen = Screen(Appearing(), width: 200, height: 100)
        screen.settle()
        #expect(screen.strings.contains("row 30") && !screen.strings.contains("row 1"))
    }

    @Test func aReaderOnlyMovesWhatItHolds() throws {
        let screen = Screen(Two(), width: 240, height: 200)
        try screen.click("move right")
        #expect(screen.strings.contains("right 20") && screen.strings.contains("left 1"))
    }

    @Test func theRowsOfAListWithSelectionCanBeReached() throws {
        let screen = Screen(Chosen(), width: 240, height: 200)
        try screen.click("jump")
        #expect(screen.strings.contains("item 30"))
    }

    @Test func aNewIdStartsTheViewAgain() throws {
        let screen = Screen(Renewed())
        try screen.click("taps 0")
        #expect(screen.strings.contains("taps 1"))
        try screen.click("renew")
        #expect(screen.strings.contains("taps 0") && !screen.strings.contains("taps 1"))
    }

    @Test func anIdDoesNotChangeTheLayout() {
        let plain = Screen(Filling(identified: false))
        let identified = Screen(Filling(identified: true))
        #expect(plain.texts.map(\.x) == identified.texts.map(\.x))
        #expect(plain.texts.map(\.y) == identified.texts.map(\.y))
    }
}
#endif
