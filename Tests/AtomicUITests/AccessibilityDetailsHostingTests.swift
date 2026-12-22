import Testing
import AppKit
import Accessibility
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor private final class AXScreen<Content: View> {
    let window: NSWindow
    let hosting: NSHostingView<Content>

    init(_ view: Content) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 260, height: 480),
                          styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
    }

    var elements: [NSAccessibilityElement] {
        hosting.accessibilityChildren() as? [NSAccessibilityElement] ?? []
    }

    func element(_ label: String) throws -> NSAccessibilityElement {
        try #require(elements.first { $0.accessibilityLabel() == label })
    }

    deinit { MainActor.assumeIsolated { window.close() } }
}

private struct Sales: AXChartDescriptorRepresentable {
    let title: String

    func makeChartDescriptor() -> AXChartDescriptor {
        AXChartDescriptor(title: title, summary: nil, xAxis: AXNumericDataAxisDescriptor(
            title: "Mes", range: 0...12, gridlinePositions: [], valueDescriptionProvider: { "\($0)" }),
            yAxis: nil, additionalAxes: [], series: [])
    }

    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        descriptor.title = title
    }
}

private struct Chart: View {
    let title: String
    var body: some View {
        Rectangle().fill(Color.red).frame(width: 40, height: 20)
            .accessibilityLabel("Gráfica")
            .accessibilityChartDescriptor(Sales(title: title))
    }
}

@MainActor @Suite(.serialized) struct AccessibilityDetailsHostingTests {
    /// An element is where its view is drawn, also after the window moves.
    @Test func elementsAreWhereTheirViewsAre() throws {
        let screen = AXScreen(VStack(spacing: 0) {
            Button("Arriba") {}
            Color.red.frame(width: 200, height: 300)
            Button("Abajo") {}
        })
        func drawn(_ label: String) throws -> NSRect {
            let text = try #require(screen.hosting.presentedItems.first {
                if case .text(label, _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
            })
            let rect = NSRect(x: text.frame.x, y: text.frame.y, width: text.size.width, height: text.size.height)
            return screen.window.convertToScreen(screen.hosting.convert(rect, to: nil))
        }
        for origin in [NSPoint(x: 100, y: 100), NSPoint(x: 240, y: 180)] {
            screen.window.setFrameOrigin(origin)
            for label in ["Arriba", "Abajo"] {
                let frame = try screen.element(label).accessibilityFrame()
                #expect(try frame.contains(drawn(label).insetBy(dx: 1, dy: 1)), "\(label) \(frame)")
            }
        }
        let top = try screen.element("Arriba").accessibilityFrame(), bottom = try screen.element("Abajo").accessibilityFrame()
        #expect(top.minY > bottom.maxY)
    }

    @Test func valueHintIdentifierAndSelectionReachTheElement() throws {
        let screen = AXScreen(Button("Guardar") {}
            .accessibilityValue("3 cambios")
            .accessibilityHint("Guarda el archivo")
            .accessibilityIdentifier("save")
            .accessibilityAddTraits(.isSelected))
        let element = try screen.element("Guardar")
        #expect(element.accessibilityRole() == .button)
        #expect(element.accessibilityValue() as? String == "3 cambios")
        #expect(element.accessibilityHelp() == "Guarda el archivo")
        #expect(element.accessibilityIdentifier() == "save")
        #expect(element.isAccessibilitySelected())
    }

    @Test func traitsChooseHowTheElementIsPresented() throws {
        let screen = AXScreen(VStack {
            Text("Título").accessibilityHeading(.h2)
            Text("Sección").accessibilityAddTraits(.isHeader)
            Button("Ir") {}.accessibilityRemoveTraits(.isButton).accessibilityAddTraits(.isLink)
            Text("Buscar").accessibilityAddTraits(.isSearchField)
            Text("Activo").accessibilityAddTraits(.isToggle)
            Text("Foto").accessibilityAddTraits(.isImage).accessibilityRemoveTraits(.isStaticText)
            Text("Aviso").accessibilityAddTraits(.isModal)
            Button("Nada") {}.accessibilityRemoveTraits(.isButton)
        })
        let heading = try screen.element("Título")
        #expect(heading.accessibilityRole()?.rawValue == "AXHeading")
        #expect((heading.accessibilityValue() as? NSNumber)?.intValue == 2)
        #expect(try screen.element("Sección").accessibilityRole()?.rawValue == "AXHeading")
        #expect(try screen.element("Ir").accessibilityRole() == .link)
        let search = try screen.element("Buscar")
        #expect(search.accessibilityRole() == .textField && search.accessibilitySubrole() == .searchField)
        #expect(try screen.element("Activo").accessibilityRole() == .checkBox)
        #expect(try screen.element("Foto").accessibilityRole() == .image)
        #expect(try screen.element("Aviso").isAccessibilityModal())
        let nothing = try screen.element("Nada")
        #expect(nothing.accessibilityRole() == .group)
        #expect(nothing.accessibilityPerformPress())
    }

    @Test func customContentIsOfferedApartFromTheLabel() throws {
        let screen = AXScreen(Text("Ana")
            .accessibilityCustomContent("Edad", "34")
            .accessibilityCustomContent(AccessibilityCustomContentKey("Ciudad"), Text("Lima"), importance: .high)
            .accessibilityCustomContent("Edad", "35"))
        let provider = try #require(try screen.element("Ana") as? AXCustomContentProvider)
        let content = try #require(provider.accessibilityCustomContent)
        #expect(content.map(\.label) == ["Ciudad", "Edad"])
        #expect(content.map(\.value) == ["Lima", "35"])
        #expect(content.map(\.importance) == [AXCustomContent.Importance.high, .default])
    }

    @Test func aChartIsDescribedAndKeptUpToDate() throws {
        let screen = AXScreen(Chart(title: "Ventas"))
        let chart = try #require(try screen.element("Gráfica") as? AXChart)
        let descriptor = try #require(chart.accessibilityChartDescriptor)
        #expect(descriptor.title == "Ventas")

        screen.hosting.rootView = Chart(title: "Ventas 2026")
        screen.hosting.layout()
        let updated = try #require((try screen.element("Gráfica") as? AXChart)?.accessibilityChartDescriptor)
        #expect(updated === descriptor)
        #expect(updated.title == "Ventas 2026")
    }

    @Test func theKindOfTextIsKeptForTheViews() throws {
        let view = Text("let x = 1").accessibilityTextContentType(.sourceCode).accessibilityHeading(.h3)
        #expect(view.modifier.details.textContentType == .sourceCode)
        #expect(view.modifier.details.headingLevel == .h3)
    }
}
