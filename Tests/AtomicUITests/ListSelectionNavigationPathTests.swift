#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Fruit: Identifiable {
    let id: String
}

private let fruits = ["apple", "banana", "cherry", "date"].map(Fruit.init)

private final class Log {
    var taps = 0
}

private struct SingleList: View {
    let log: Log
    @State private var chosen: String?

    var body: some View {
        VStack {
            Text("chosen \(chosen ?? "none")")
            Button("pick cherry") { chosen = "cherry" }
            List(fruits, selection: $chosen) { fruit in
                HStack {
                    Text(fruit.id)
                    Spacer()
                    Button("eat \(fruit.id)") { log.taps += 1 }
                }
            }
        }
    }
}

private struct MultiList: View {
    @State private var chosen: Set<Int> = []

    var body: some View {
        VStack {
            Text("chosen \(chosen.sorted().map(String.init).joined(separator: ","))")
            List(selection: $chosen) {
                Section("Low") {
                    Text("one").tag(1)
                    Text("two").tag(2)
                }
                Section("High") {
                    ForEach([3, 4], id: \.self) { Text("number \($0)") }
                }
            }
        }
    }
}

private struct Planet: Hashable {
    let name: String
}

private struct PathStack: View {
    @State private var path: [Planet]

    init(path: [Planet] = []) {
        _path = State(wrappedValue: path)
    }

    var body: some View {
        VStack {
            Text("path \(path.map(\.name).joined(separator: "/"))")
            HStack {
                Button("jump") { path = [Planet(name: "Venus"), Planet(name: "Mars")] }
                Button("clear") { path.removeAll() }
            }
            NavigationStack(path: $path) {
                VStack {
                    Text("root page")
                    NavigationLink("go Earth", value: Planet(name: "Earth"))
                }
                .navigationDestination(for: Planet.self) { planet in
                    PlanetPage(planet: planet)
                }
            }
        }
    }
}

private struct PlanetPage: View {
    let planet: Planet
    @State private var visits = 0

    var body: some View {
        VStack {
            Text("on \(planet.name)")
            Button("visits \(visits)") { visits += 1 }
            NavigationLink("moon", destination: Text("the moon of \(planet.name)"))
            NavigationLink("go Pluto", value: Planet(name: "Pluto"))
        }
        .navigationTitle(planet.name)
    }
}

private struct FreePathStack: View {
    @State private var path = NavigationPath()

    var body: some View {
        VStack {
            Text("depth \(path.count)")
            NavigationStack(path: $path) {
                NavigationLink("number", value: 7)
                    .navigationDestination(for: Int.self) { number in
                        VStack {
                            Text("number is \(number)")
                            NavigationLink("word", value: "seven")
                        }
                        .navigationDestination(for: String.self) { Text("word is \($0)") }
                    }
            }
        }
    }
}

private struct OwnPathStack: View {
    var body: some View {
        NavigationStack {
            NavigationLink(value: 2) { Text("open two") }
                .navigationDestination(for: Int.self) { Text("page \($0)") }
        }
    }
}

@MainActor @Suite(.serialized) struct ListSelectionNavigationPathTests {
    private func screen<V: View>(_ view: V, height: Double = 320) -> Screen<V> {
        let screen = Screen(view, width: 320, height: height)
        screen.settle()
        return screen
    }

    /// The texts of the rows that are highlighted.
    private func highlighted<V: View>(_ screen: Screen<V>) -> [String] {
        let items = screen.hosting.presentedItems
        let marks = items.filter {
            // The accent while the keyboard is on the list, and gray otherwise.
            guard case let .path(_, red, _, blue, alpha, false, _, _)? = $0.content, alpha > 0 else { return false }
            return blue > red + 0.3 || abs(red - 220 / 255) < 0.01
        }
        return screen.texts.filter { text in
            marks.contains { text.y >= $0.frame.y && text.y < $0.frame.y + $0.size.height }
        }.map(\.string).filter { !$0.hasPrefix("eat ") }
    }

    private func click<V: View>(_ string: String, in screen: Screen<V>, _ modifiers: NSEvent.ModifierFlags) throws {
        let text = try #require(screen.texts.last { $0.string == string })
        let location = screen.hosting.convert(NSPoint(x: text.x + 2, y: text.y + 2), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            if type == .leftMouseDown {
                screen.hosting.mouseDown(with: event)
            } else {
                screen.hosting.mouseUp(with: event)
            }
        }
        screen.settle()
    }

    @Test func aClickOnARowSelectsItAndItsButtonsStillWork() throws {
        let log = Log()
        let screen = screen(SingleList(log: log))
        #expect(highlighted(screen).isEmpty)
        try screen.click("banana")
        #expect(screen.strings.contains("chosen banana") && highlighted(screen) == ["banana"])
        try screen.click("eat date")
        #expect(log.taps == 1 && screen.strings.contains("chosen banana"))
        try screen.click("pick cherry")
        #expect(highlighted(screen) == ["cherry"])
    }

    @Test func commandAndShiftChooseSeveralRows() throws {
        let screen = screen(MultiList())
        #expect(screen.strings.contains("Low") && screen.strings.contains("High"))
        try click("two", in: screen, [])
        try click("number 4", in: screen, .command)
        #expect(screen.strings.contains("chosen 2,4") && highlighted(screen) == ["two", "number 4"])
        try click("number 4", in: screen, .command)
        #expect(screen.strings.contains("chosen 2"))
        try click("one", in: screen, [])
        try click("number 3", in: screen, .shift)
        #expect(screen.strings.contains("chosen 1,2,3"))
        try click("High", in: screen, [])
        #expect(screen.strings.contains("chosen 1,2,3"))
    }

    @Test func linksWriteThePathAndThePathShowsThePages() throws {
        let screen = screen(PathStack())
        try screen.click("go Earth")
        screen.settle()
        #expect(screen.strings.contains("path Earth") && screen.strings.contains("on Earth"))
        #expect(!screen.strings.contains("root page"))
        try screen.click("visits 0")
        try screen.click("go Pluto")
        #expect(screen.strings.contains("path Earth/Pluto") && screen.strings.contains("on Pluto"))
        try screen.click("‹ Back")
        #expect(screen.strings.contains("path Earth") && screen.strings.contains("visits 1"))
        try screen.click("moon")
        #expect(screen.strings.contains("the moon of Earth") && screen.strings.contains("path Earth"))
        try screen.click("‹ Back")
        #expect(screen.strings.contains("on Earth"))
        try screen.click("jump")
        screen.settle()
        #expect(screen.strings.contains("on Mars") && !screen.strings.contains("on Earth"))
        try screen.click("‹ Back")
        #expect(screen.strings.contains("on Venus"))
        try screen.click("clear")
        #expect(screen.strings.contains("root page") && !screen.strings.contains("on Venus"))
    }

    @Test func aPathGivenFromTheStartIsShown() {
        let screen = screen(PathStack(path: [Planet(name: "Saturn")]))
        screen.settle()
        #expect(screen.strings.contains("on Saturn") && screen.strings.contains("Saturn"))
    }

    @Test func aNavigationPathTakesValuesOfSeveralTypes() throws {
        let screen = screen(FreePathStack())
        try screen.click("number")
        screen.settle()
        #expect(screen.strings.contains("number is 7") && screen.strings.contains("depth 1"))
        try screen.click("word")
        screen.settle()
        #expect(screen.strings.contains("word is seven") && screen.strings.contains("depth 2"))
    }

    @Test func aStackWithoutAPathKeepsItsOwn() throws {
        let screen = screen(OwnPathStack())
        try screen.click("open two")
        screen.settle()
        #expect(screen.strings.contains("page 2"))
        try screen.click("‹ Back")
        #expect(screen.strings.contains("open two"))
    }
}
#endif
