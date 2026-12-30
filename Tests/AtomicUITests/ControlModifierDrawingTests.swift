#if os(macOS)
import AppKit
import Testing
import AtomicRender
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct AnnotatedMenuStyle: MenuStyle {
    func makeBody(configuration: MenuStyleConfiguration) -> some View {
        HStack { Text("Styled"); Menu(configuration) }
    }
}

private struct PositionedPopover: View {
    @State private var isPresented = false

    var body: some View {
        // The arrow points at the bottom edge of the anchor, so the panel opens under it.
        Button("Open") { isPresented = true }
            ._anchoredPopover(isPresented: $isPresented, attachmentAnchor: .point(UnitPoint(x: 0.5, y: 1)), arrowEdge: .bottom) {
                Text("Details")
            }
            .frame(width: 300, height: 240, alignment: .topLeading)
            .padding(20)
    }
}

@MainActor @Suite(.serialized) struct ControlModifierDrawingTests {
    @Test func anInsetListMovesRowsInFromTheEdges() throws {
        let plain = Screen(List { Text("Row") }.listStyle(.plain))
        let inset = Screen(List { Text("Row") }.listStyle(.inset))
        let plainRow = try #require(plain.texts.first { $0.string == "Row" })
        let insetRow = try #require(inset.texts.first { $0.string == "Row" })
        #expect(insetRow.x > plainRow.x)
        #expect(insetRow.y > plainRow.y)
    }

    @Test func aPlainTextFieldKeepsItsTextAndOmitsTheBorder() {
        let bordered = Screen(TextField("Prompt", text: .constant("Value"))
            .textFieldStyle(RoundedBorderTextFieldStyle()))
        let plain = Screen(TextField("Prompt", text: .constant("Value"))
            .textFieldStyle(PlainTextFieldStyle()))
        #expect(bordered.strings == ["Value"])
        #expect(plain.strings == ["Value"])
        // The bordered style is drawn by the platform's rounded bezel; the plain style draws none.
        #expect(bordered.hosting.presentedItems.contains { item in
            if case let .control(control)? = item.content { return control.kind == .textFieldRounded }
            return false
        })
        #expect(!plain.hosting.presentedItems.contains { if case .control? = $0.content { true } else { false } })
    }

    /// In SwiftUI too the menu is where the style puts `Menu(configuration)`, and what is around it is not part of it.
    @Test func aMenuStyleDrawsAroundTheMenuItIsGiven() throws {
        let screen = Screen(Menu("File") { Button("Save") {} }.menuStyle(AnnotatedMenuStyle()))
        var opened: [[String]] = []
        screen.hosting.optionMenuPresenter = { titles, _, _ in opened.append(titles) }
        screen.settle()
        #expect(screen.strings.contains("Styled"))
        #expect(!screen.strings.contains("Save"))
        #expect(screen.hosting.presentedItems.filter { if case .control? = $0.content { true } else { false } }.count == 1)
        try screen.click("Styled")
        #expect(opened.isEmpty)
        try screen.click("File")
        #expect(opened == [["Save"]])
    }

    private struct Boxed: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { HStack { Text("Boxed"); configuration.label } }
    }

    /// Measured in SwiftUI: the button of a menu is drawn as the style of the buttons around says.
    @Test func theButtonOfAMenuFollowsTheButtonStyle() throws {
        func controls(_ view: some View) -> [RenderControl] {
            Screen(view).hosting.presentedItems.compactMap { if case let .control(control)? = $0.content { control } else { nil } }
        }
        func arrows(_ view: some View) -> Int {
            Screen(view).hosting.presentedItems.filter { if case .path? = $0.content { $0.size.width < 9 } else { false } }.count
        }
        let menu = Menu("File") { Button("Save") {} }
        #expect(controls(menu).map(\.showsIndicator) == [true])
        #expect(controls(menu.menuIndicator(.hidden)).map(\.showsIndicator) == [false])
        #expect(controls(menu.menuStyle(.button).buttonStyle(.bordered)).count == 1)
        #expect(controls(menu.menuStyle(.button).buttonStyle(.borderless)).isEmpty)
        #expect(arrows(menu.menuStyle(.button).buttonStyle(.borderless)) == 1)
        #expect(controls(menu.buttonStyle(.plain)).isEmpty)
        #expect(arrows(menu.buttonStyle(.plain)) == 0)

        let own = Screen(menu.buttonStyle(Boxed()))
        var opened: [[String]] = []
        own.hosting.optionMenuPresenter = { titles, _, _ in opened.append(titles) }
        own.settle()
        #expect(own.strings.contains("Boxed"))
        try own.click("File")
        #expect(opened == [["Save"]])
    }

    /// Measured in SwiftUI: without its arrow a picker is 16 points narrower.
    @Test func aPickerHidesItsArrowAsAMenuDoes() throws {
        func bezel(_ visibility: Visibility) throws -> (arrow: Bool, width: Double) {
            let picker = Picker("Choice", selection: .constant(1)) { Text("First").tag(1) }.labelsHidden().fixedSize()
            for item in Screen(picker.menuIndicator(visibility)).hosting.presentedItems {
                if case let .control(control)? = item.content { return (control.showsIndicator, Double(item.size.width)) }
            }
            throw CancellationError()
        }
        let shown = try bezel(.visible), hidden = try bezel(.hidden)
        #expect(shown.arrow && !hidden.arrow)
        #expect(shown.width - hidden.width == 16)
    }

    @Test func aBorderlessButtonStyleHugsTheMenuAndTheMenuStyleFills() throws {
        func arrow(_ view: some View) throws -> Double {
            Double(try #require(Screen(view.frame(width: 200)).hosting.presentedItems.first {
                if case .path? = $0.content { $0.size.width < 9 } else { false }
            }).frame.x)
        }
        let menu = Menu("File") { Button("Save") {} }
        #expect(try arrow(menu.menuStyle(.borderlessButton)) > arrow(menu.buttonStyle(.borderless)) + 40)
    }

    @Test func aStyledMenuKeepsItsPrimaryAction() throws {
        var saved = 0
        let screen = Screen(Menu("File") { Button("Copy") {} } primaryAction: { saved += 1 }.menuStyle(AnnotatedMenuStyle()))
        try screen.click("File")
        #expect(saved == 1)
    }

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func toolbarMenuUsesTheSameSymbolEmphasisAsItsNeighborWithoutAHoverBezel(appearance: NSAppearance.Name) throws {
        let screen = Screen(HStack {
            Menu { Button("Save") {} } label: { Image(systemName: "tray.and.arrow.down") }
            Button {} label: { Image(systemName: "plus") }
                .buttonStyle(.borderless)
        }.environment(\._isInToolbar, true))
        screen.hosting.appearance = NSAppearance(named: appearance)
        screen.hosting.viewDidChangeEffectiveAppearance()
        screen.settle()

        func symbol(_ name: String) -> (item: DisplayListItem, alpha: Double)? {
            for item in screen.hosting.presentedItems {
                if case let .symbol(symbolName, _, _, _, _, alpha, _)? = item.content, symbolName == name {
                    return (item, alpha)
                }
            }
            return nil
        }

        let menuIcon = try #require(symbol("tray.and.arrow.down"))
        let buttonIcon = try #require(symbol("plus"))
        // Both are drawn as secondary text, each in the way its style does.
        #expect((0.5...0.55).contains(menuIcon.alpha) && (0.5...0.55).contains(buttonIcon.alpha))

        let point = NSPoint(x: menuIcon.item.frame.x + 2, y: menuIcon.item.frame.y + 2)
        let move = try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: screen.hosting.convert(point, to: nil), modifierFlags: [],
            timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 0, pressure: 0))
        screen.hosting.mouseMoved(with: move)
        screen.settle()
        #expect(!screen.hosting.presentedItems.contains {
            // Only the arrow of the menu is a path.
            if case let .path(_, _, _, _, alpha, _, _, _)? = $0.content { return alpha > 0 && $0.size.width > 9 }
            return false
        })
    }

    @Test func controlSizeChangesTheDrawnButtonAndItsPressArea() throws {
        func heights<V: View>(of screen: Screen<V>) -> (paint: Double?, press: Double?) {
            let items = screen.hosting.presentedItems
            let paint = items.first { if case .control? = $0.content { true } else { false } }?.size.height
            let press = items.first {
                if case let .hitRegion(region)? = $0.content { return region.kind == .press }
                return false
            }?.size.height
            return (paint.map { Double($0) }, press.map { Double($0) })
        }
        let mini = heights(of: Screen(Button("OK") {}.controlSize(.mini)))
        let regular = heights(of: Screen(Button("OK") {}.controlSize(.regular)))
        #expect(try #require(mini.paint) < #require(regular.paint))
        #expect(mini.paint == mini.press)
        #expect(regular.paint == regular.press)
    }

    @Test func drawnPopoverAttachesToItsSourceAndDismissesOnAnOutsideClick() throws {
        let screen = Screen(PositionedPopover(), width: 340, height: 280)
        #expect(!screen.strings.contains("Details"))
        try screen.click("Open")
        let anchor = try #require(screen.texts.first { $0.string == "Open" })
        let popup = try #require(screen.texts.first { $0.string == "Details" })
        #expect(popup.y > anchor.y)
        #expect(popup.y - anchor.y < 70)
        #expect(abs(popup.x - anchor.x) < 40)
        screen.click(x: 320, y: 260)
        #expect(!screen.strings.contains("Details"))
    }
}
#endif
