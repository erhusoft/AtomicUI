#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

/// A window whose elements are read as assistive technologies do.
@MainActor final class AccessibleScreen<Content: View> {
    let window: AppKit.NSWindow
    let hosting: NSHostingView<Content>

    init(_ view: Content, width: Double = 400, height: Double = 500) {
        window = AppKit.NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                                 styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = []
        window.contentView = hosting
        settle()
    }

    deinit { MainActor.assumeIsolated { window.close() } }

    func settle() {
        hosting.layout()
        hosting.layout()
    }

    /// The ones of our views; those of AppKit's are the views themselves.
    var elements: [NSAccessibilityElement] {
        (hosting.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityElement }
    }

    var all: [NSAccessibilityElement] { elements.flatMap(Self.withDescendants) }

    private static func withDescendants(_ element: NSAccessibilityElement) -> [NSAccessibilityElement] {
        [element] + (element.accessibilityChildren() as? [NSAccessibilityElement] ?? []).flatMap(withDescendants)
    }

    func element(_ name: String) throws -> NSAccessibilityElement {
        try #require(all.first { $0.accessibilityLabel() ?? $0.accessibilityValue() as? String == name }, "\(outline)")
    }

    /// A line for each element, inside the ones that have it: role, label and `=value`.
    var outline: [String] { elements.flatMap { Self.lines($0, 0) } }

    private static func lines(_ element: NSAccessibilityElement, _ depth: Int) -> [String] {
        var line = String(repeating: "  ", count: depth) + (element.accessibilityRole()?.rawValue ?? "-")
        if let label = element.accessibilityLabel(), !label.isEmpty { line += " " + label }
        if let value = element.accessibilityValue() { line += " =\(value)" }
        if !element.isAccessibilityEnabled() { line += " off" }
        return [line] + (element.accessibilityChildren() as? [NSAccessibilityElement] ?? []).flatMap { lines($0, depth + 1) }
    }
}

/// What assistive technologies are told of the views, as SwiftUI does on the Mac.
@MainActor @Suite(.serialized) struct AccessibilityTreeTests {
    private func outline(_ view: some View) -> [String] { AccessibleScreen(view).outline }

    @Test func aTextIsTheValueOfItsElement() {
        #expect(outline(VStack {
            Text("a")
            Text("b").accessibilityLabel("B")
            Text("c").accessibilityValue("3")
            Text("d").accessibilityAddTraits(.isHeader)
            Text("e").disabled(true)
            Text("f").badge("nuevo")
            Text(verbatim: "")
        }) == ["AXStaticText =a", "AXStaticText =B", "AXStaticText c =3", "AXHeading d", "AXStaticText =e off",
               "AXStaticText f =nuevo"])
    }

    @Test func whatIsCutOutIsReadAndWhatIsTransparentIsNot() {
        #expect(outline(VStack {
            Text("fuera").offset(x: 900)
            Text("cortado").offset(y: 50).frame(width: 50, height: 10).clipped()
            Text("nada").opacity(0)
            Text("oculto").hidden()
            Text("callado").accessibilityHidden(true)
        }) == ["AXStaticText =fuera", "AXStaticText =cortado"])
    }

    @Test func buttonsAreOneElementWithTheTextsInThem() throws {
        var pressed = 0
        let screen = AccessibleScreen(VStack {
            Button("a") { pressed += 1 }
            Button {} label: { VStack { Text("m"); Text("n") } }
            Button {} label: { Label("título", systemImage: "star") }
            Button("quieto") { pressed += 10 }.disabled(true)
        })
        #expect(screen.outline == ["AXButton a", "AXButton m, n", "AXButton título", "AXButton quieto off"])
        #expect(try screen.element("a").accessibilityPerformPress())
        #expect(try !screen.element("quieto").accessibilityPerformPress())
        #expect(pressed == 1)
    }

    @Test func theTitleOfAControlNamesIt() throws {
        let screen = AccessibleScreen(VStack {
            Toggle("casilla", isOn: .constant(true))
            Toggle("interruptor", isOn: .constant(true)).toggleStyle(.switch)
            Toggle("escondida", isOn: .constant(false)).labelsHidden()
            Slider(value: .constant(0.5), in: 0...2) { Text("volumen") }
            TextField("nombre", text: .constant("Ana"))
            ProgressView("carga", value: 0.25)
        })
        #expect(screen.outline == [
            "AXCheckBox casilla =1", "AXStaticText =interruptor", "AXCheckBox =1", "AXCheckBox escondida =0",
            "AXStaticText =volumen", "AXSlider =0.5", "AXTextField =Ana", "AXProgressIndicator carga =0.25",
        ], "\(screen.outline)")
        let title = try screen.element("interruptor")
        let named = screen.all.filter { $0.accessibilityTitleUIElement() as? NSAccessibilityElement === title }
        #expect(named.map { $0.accessibilitySubrole() } == [.switch])
        #expect(title.accessibilityServesAsTitleForUIElements()?.count == 1)
        let slider = try #require(screen.all.first { $0.accessibilityRole() == .slider })
        #expect(slider.accessibilityMaxValue() as? Double == 2)
        #expect(try #require(screen.all.first { $0.accessibilityRole() == .textField }).accessibilityPlaceholderValue() == "nombre")
    }

    @Test func controlsAnswerToTheActionsOfTheirRole() throws {
        struct Controls: View {
            @State var isOn = false
            @State var amount = 0.5
            @State var name = "Ana"
            @State var date = Date(timeIntervalSince1970: 0)
            var body: some View {
                Toggle("casilla", isOn: $isOn)
                Slider(value: $amount, in: 0...1).accessibilityLabel("volumen")
                TextField("nombre", text: $name).accessibilityLabel("nombre")
                DatePicker("día", selection: $date, displayedComponents: .date).labelsHidden()
                Text("\(isOn) \(amount > 0.5) \(name)")
            }
        }
        let screen = AccessibleScreen(VStack { Controls() })
        #expect(try screen.element("casilla").accessibilityPerformPress())
        #expect(try screen.element("volumen").accessibilityPerformIncrement())
        try screen.element("nombre").setAccessibilityValue("Luz")
        screen.settle()
        #expect(screen.outline.last == "AXStaticText =true true Luz")
        // The date picker is AppKit's, which answers for itself.
        let children = (screen.hosting.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityProtocol }
        let date = try #require(children.first { $0.accessibilityRole()?.rawValue == "AXDateTimeArea" })
        #expect(date.accessibilityLabel() == "día")
        #expect(date.accessibilityValue() as? Date == Date(timeIntervalSince1970: 0))
    }

    @Test func aLabelIsReadOnce() {
        #expect(outline(VStack {
            Label("ambos", systemImage: "star")
            Label("título", systemImage: "star").labelStyle(.titleOnly)
            Label("icono", systemImage: "star").labelStyle(.iconOnly)
        }) == ["AXStaticText =ambos", "AXStaticText =título", "AXImage icono"])
    }

    @Test func groupsHaveTheirElementsInside() {
        #expect(outline(VStack {
            GroupBox("caja") { Text("a") }
            DisclosureGroup("más", isExpanded: .constant(true)) { Text("b") }
            ScrollView { Text("c") }.frame(height: 40)
            ControlGroup { Button("d") {}; Button("e") {} }
            HStack { Text("f"); Text("g") }.accessibilityElement(children: .contain).accessibilityLabel("juntos")
        }) == ["AXGroup", "  AXHeading caja", "  AXStaticText =a", "AXDisclosureTriangle más =1", "AXStaticText =b",
               "AXScrollArea", "  AXStaticText =c", "AXGroup", "  AXButton d", "  AXButton e", "AXGroup juntos",
               "  AXStaticText =f", "  AXStaticText =g"])
    }

    @Test func listsHaveRowsThatCanBeChosen() throws {
        struct Rows: View {
            @State var chosen: Int? = 1
            var body: some View {
                List(selection: $chosen) {
                    ForEach(0..<2) { Text("fila \($0)") }
                    Section("S") { Button("d") {} }
                }
            }
        }
        let screen = AccessibleScreen(Rows())
        #expect(screen.outline == ["AXScrollArea", "  AXOutline", "    AXRow", "      AXStaticText =fila 0", "    AXRow",
                                   "      AXStaticText =fila 1", "    AXRow", "      AXStaticText =S", "    AXRow", "      AXButton d"],
                "\(screen.outline)")
        func rows() -> [NSAccessibilityElement] { screen.all.filter { $0.accessibilityRole() == .row } }
        #expect(rows().map { $0.isAccessibilitySelected() } == [false, true, false, false])
        #expect(rows()[0].accessibilityPerformPress())
        screen.settle()
        #expect(rows().map { $0.isAccessibilitySelected() } == [true, false, false, false])
    }

    @Test func combinedElementsAreReadAsOne() throws {
        var heard: [String] = []
        let screen = AccessibleScreen(VStack {
            HStack { Text("a"); Text("b").accessibilityAddTraits(.isHeader) }.accessibilityElement(children: .combine)
            HStack { Button("c") { heard.append("c") }; Button("d") { heard.append("d") } }.accessibilityElement(children: .combine)
            HStack { Text("e"); Toggle("f", isOn: .constant(true)) }.accessibilityElement(children: .combine)
            HStack { Text("g"); Text("h") }.accessibilityElement().accessibilityLabel("solo")
        })
        #expect(screen.outline == ["AXHeading a, b", "AXButton c", "AXCheckBox e =1", "AXUnknown solo"], "\(screen.outline)")
        let buttons = try screen.element("c")
        #expect(buttons.accessibilityCustomActions()?.map(\.name) == ["d"])
        #expect(buttons.accessibilityPerformPress())
        #expect(buttons.accessibilityCustomActions()?.first?.handler?() == true)
        #expect(heard == ["c", "d"])
    }

    @Test func otherViewsCanSayWhatAViewIs() throws {
        let screen = AccessibleScreen(VStack {
            Rectangle().accessibilityLabel("gráfica").accessibilityChildren { Text("ene"); Text("feb") }
            HStack { Text("p"); Text("q") }.accessibilityRepresentation { Toggle("r", isOn: .constant(false)) }
            Text("base").accessibilityLabel { $0; Text("más") }
            Button("b") {}.accessibilityLabel { _ in Text("otro"); Image(systemName: "star") }
        })
        #expect(screen.outline == ["AXGroup gráfica", "  AXStaticText =ene", "  AXStaticText =feb", "AXCheckBox r =0",
                                   "AXStaticText =base, más", "AXButton otro"], "\(screen.outline)")
    }

    @Test func viewsAreTiedToOthers() throws {
        struct Tied: View {
            @Namespace var names
            var body: some View {
                Text("título").accessibilityLabeledPair(role: .label, id: 1, in: names)
                Text("dato").accessibilityLabeledPair(role: .content, id: 1, in: names)
                ForEach(1..<4) { Text("g\($0)").accessibilityLinkedGroup(id: 7, in: names) }
            }
        }
        let screen = AccessibleScreen(VStack { Tied() })
        #expect(try screen.element("dato").accessibilityTitleUIElement() as? NSAccessibilityElement === screen.element("título"))
        let linked = try #require(try screen.element("g2").accessibilityLinkedUIElements() as? [NSAccessibilityElement])
        #expect(linked.map { $0.accessibilityValue() as? String } == ["g1", "g3"])
    }

    @Test func actionsAreOfferedTheLastOneFirst() throws {
        var heard: [String] = []
        let screen = AccessibleScreen(VStack {
            Text("a").accessibilityAction(named: "x") { heard.append("x") }.accessibilityAction(named: "y") {}
            Text("b").accessibilityActions { Button("uno") { heard.append("uno") }; Button("dos") {} }
            Text("c").accessibilityAction { heard.append("pulsado") }
            Text("d").accessibilityAction(.escape) { heard.append("salir") }.accessibilityAction(.delete) { heard.append("borrar") }
            Text("e").help("ayuda")
            Text("f").accessibilityAdjustableAction { heard.append($0 == .increment ? "más" : "menos") }
        })
        func names(_ label: String) throws -> [String]? { try screen.element(label).accessibilityCustomActions()?.map(\.name) }
        #expect(try names("a") == ["y", "x"])
        #expect(try names("b") == ["dos", "uno"])
        #expect(try screen.element("a").accessibilityCustomActions()?.last?.handler?() == true)
        #expect(try screen.element("b").accessibilityCustomActions()?.last?.handler?() == true)
        #expect(try screen.element("c").accessibilityRole() == .button)
        #expect(try screen.element("c").accessibilityPerformPress())
        #expect(try screen.element("d").accessibilityPerformCancel())
        #expect(try screen.element("d").accessibilityPerformDelete())
        #expect(try screen.element("e").accessibilityHelp() == "ayuda")
        #expect(try screen.element("f").accessibilityPerformDecrement())
        #expect(heard == ["x", "uno", "pulsado", "salir", "borrar", "menos"])
    }

    /// What an action does is what its view says now, though nothing else of it changed.
    @Test func actionsKnowTheLatestState() throws {
        var heard: [Int] = []
        struct Counter: View {
            @State var count = 0
            let hear: (Int) -> Void
            var body: some View {
                let count = count
                Button("sumar") { self.count += 1 }
                Text("decir").accessibilityAction { hear(count) }
            }
        }
        let screen = AccessibleScreen(VStack { Counter { heard.append($0) } })
        for _ in 0..<2 {
            #expect(try screen.element("decir").accessibilityPerformPress())
            #expect(try screen.element("sumar").accessibilityPerformPress())
            screen.settle()
        }
        #expect(heard == [0, 1])
    }

    @Test func aModalViewKeepsTheRestAway() {
        let screen = AccessibleScreen(VStack { Text("detrás"); Text("aviso").accessibilityAddTraits(.isModal) })
        #expect(screen.outline == ["AXStaticText =aviso"])
        #expect(screen.elements.first?.isAccessibilityModal() == true)
    }

    @Test func thePriorityChangesTheOrderOfReading() {
        #expect(outline(VStack { Text("a"); Text("b").accessibilitySortPriority(1); Text("c").accessibilitySortPriority(-1); Text("d") })
                == ["AXStaticText =b", "AXStaticText =a", "AXStaticText =d", "AXStaticText =c"])
    }

    @Test func anElementIsTheSameWhileItsViewIs() throws {
        struct Counter: View {
            @State var count = 0
            var body: some View { Button("sumar") { count += 1 }; Text("van \(count)") }
        }
        let screen = AccessibleScreen(VStack { Counter() })
        let before = screen.elements
        #expect(try screen.element("sumar").accessibilityPerformPress())
        screen.settle()
        #expect(screen.outline == ["AXButton sumar", "AXStaticText =van 1"])
        #expect(zip(screen.elements, before).allSatisfy { $0 === $1 })
    }
}
#endif
