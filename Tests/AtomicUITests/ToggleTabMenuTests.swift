#if os(macOS)
import AppKit
import Testing
import AtomicRender
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log {
    var chosen: [String] = []
    var menus: [(titles: [String], choose: (Int) -> Void)] = []
}

private struct Switches<Style: ToggleStyle>: View {
    @State private var on = false
    let style: Style

    var body: some View {
        VStack {
            Toggle("Wifi", isOn: $on).toggleStyle(style)
            Text(on ? "is on" : "is off")
        }
    }
}

private struct Tabs: View {
    @State private var total = 0

    var body: some View {
        VStack {
            Button("outside \(total)") { total += 1 }
            TabView {
                Counter(total: total).tabItem { Text("One") }
                Text("second page \(total)").tabItem { Label("Two", systemImage: "2.circle") }
            }
        }
    }
}

private struct Counter: View {
    let total: Int
    @State private var count = 0

    var body: some View {
        VStack {
            Text("first page \(total)")
            Button("count \(count)") { count += 1 }
        }
    }
}

private struct SelectedTabs: View {
    @State private var tab = "b"

    var body: some View {
        VStack {
            TabView(selection: Binding(get: { tab }, set: { tab = $0 })) {
                Text("page a").tabItem { Text("A") }.tag("a")
                Text("page b").tag("b").tabItem { Text("B") }
                ForEach(["c", "d"], id: \.self) { name in
                    Text("page \(name)").tabItem { Text(name.uppercased()) }
                }
            }
            Text("selected \(tab)")
            Button("go a") { tab = "a" }
        }
    }
}

private struct Menus: View {
    let log: Log
    @State private var last = "none"

    var body: some View {
        VStack {
            Menu("Actions") {
                Button("Copy") { last = "copy" }
                Button("Off") { last = "off" }.disabled(true)
                ForEach(["Paste", "Cut"], id: \.self) { name in
                    Button(name) { last = name }
                }
            }
            Text("last \(last)")
        }
    }
}

@MainActor @Suite(.serialized) struct ToggleTabMenuTests {
    @Test func aCheckboxTogglesByItsLabelAndShowsItsMark() throws {
        let screen = Screen(Switches(style: DefaultToggleStyle()))
        func box() -> (isOn: Bool, frame: NSRect)? {
            for item in screen.hosting.presentedItems {
                if case let .control(control)? = item.content, control.kind == .checkbox {
                    return (control.isOn, NSRect(x: item.frame.x, y: item.frame.y, width: item.size.width,
                                                 height: item.size.height))
                }
            }
            return nil
        }
        #expect(screen.strings.contains("is off") && box()?.isOn == false)
        try screen.click("Wifi")
        #expect(screen.strings.contains("is on") && box()?.isOn == true)
        let frame = try #require(box()).frame
        screen.click(x: frame.midX, y: frame.midY)
        #expect(screen.strings.contains("is off"))
    }

    @Test func aSwitchAndAButtonToggleTheSameWay() throws {
        let screen = Screen(Switches(style: SwitchToggleStyle()))
        let label = try #require(screen.texts.first { $0.string == "Wifi" })
        // The switch is right after its label.
        screen.click(x: label.x + 60, y: label.y + 8)
        #expect(screen.strings.contains("is on"))
        let button = Screen(Switches(style: ButtonToggleStyle()))
        try button.click("Wifi")
        #expect(button.strings.contains("is on"))
    }

    @Test func tabsShowOnePageAtATimeAndKeepTheirState() throws {
        let screen = Screen(Tabs(), width: 300, height: 240)
        #expect(screen.strings.contains("One") && screen.strings.contains("Two"))
        #expect(screen.strings.contains("first page 0") && !screen.strings.contains("second page 0"))
        try screen.click("count 0")
        try screen.click("Two")
        #expect(screen.strings.contains("second page 0") && !screen.strings.contains("count 1"))
        // What is outside still reaches the pages.
        try screen.click("outside 0")
        #expect(screen.strings.contains("second page 1"))
        try screen.click("One")
        #expect(screen.strings.contains("count 1") && screen.strings.contains("first page 1"))
    }

    @Test func tabsFireOnDisappearAndOnAppearWhileKeepingState() throws {
        final class Log { var events: [String] = [] }
        struct CounterTab: View {
            let name: String
            let log: Log
            @State private var hits = 0
            var body: some View {
                Text("\(name):\(hits)")
                    .onAppear { hits += 1; log.events.append("+\(name)(\(hits))") }
                    .onDisappear { log.events.append("-\(name)") }
            }
        }
        struct Host: View {
            let log: Log
            var body: some View {
                TabView {
                    CounterTab(name: "t0", log: log).tabItem { Text("First") }
                    CounterTab(name: "t1", log: log).tabItem { Text("Second") }
                }
            }
        }
        let log = Log()
        let screen = Screen(Host(log: log), width: 300, height: 200)
        #expect(log.events == ["+t0(1)"])
        try screen.click("Second")
        #expect(log.events == ["+t0(1)", "+t1(1)", "-t0"])
        try screen.click("First")
        #expect(log.events == ["+t0(1)", "+t1(1)", "-t0", "+t0(2)", "-t1"])
    }

    @Test func tabsFollowTheirSelectionBothWays() throws {
        let screen = Screen(SelectedTabs(), width: 300, height: 240)
        #expect(screen.strings.contains("page b"))
        try screen.click("A")
        #expect(screen.strings.contains("page a") && screen.strings.contains("selected a"))
        try screen.click("C")
        #expect(screen.strings.contains("page c") && screen.strings.contains("selected c"))
        try screen.click("go a")
        #expect(screen.strings.contains("page a"))
    }

    @Test func aMenuOffersItsButtonsAndRunsTheChosenOne() throws {
        let log = Log()
        let screen = Screen(Menus(log: log))
        screen.hosting.optionMenuPresenter = { titles, _, choose in log.menus.append((titles, choose)) }
        screen.settle()
        #expect(screen.strings.contains("Actions") && !screen.strings.contains("Copy"))
        try screen.click("Actions")
        let menu = try #require(log.menus.last)
        #expect(menu.titles == ["Copy", "Paste", "Cut"])
        menu.choose(2)
        screen.settle()
        #expect(screen.strings.contains("last Cut"))
    }
}
#endif
