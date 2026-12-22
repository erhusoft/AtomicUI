#if os(macOS)
import AppKit
import Testing
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct AnnotatedMenuStyle: MenuStyle {
    func makeBody(configuration: MenuStyleConfiguration) -> some View {
        HStack { Text("Styled"); configuration.label }
    }
}

private struct PositionedPopover: View {
    @State private var isPresented = false

    var body: some View {
        Button("Open") { isPresented = true }
            ._anchoredPopover(isPresented: $isPresented, attachmentAnchor: .point(LayoutPoint(x: 0.5, y: 1)), arrowEdge: .top) {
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

    @Test func menuStyleDrawsItsLabelAndStillOpensTheMenu() throws {
        let screen = Screen(Menu("File") { Button("Save") {} }.menuStyle(AnnotatedMenuStyle()))
        var opened: [[String]] = []
        screen.hosting.optionMenuPresenter = { titles, _, _ in opened.append(titles) }
        screen.settle()
        #expect(screen.strings.contains("Styled"))
        #expect(!screen.strings.contains("Save"))
        try screen.click("File")
        #expect(opened == [["Save"]])
    }

    @Test func controlSizeChangesTheDrawnButtonAndItsPressArea() throws {
        func heights<V: View>(of screen: Screen<V>) -> (paint: Double?, press: Double?) {
            let items = screen.hosting.presentedItems
            let paint = items.first { if case .control? = $0.content { true } else { false } }?.size.height
            let press = items.first {
                if case let .hitRegion(region)? = $0.content { return region.kind == .press }
                return false
            }?.size.height
            return (paint, press)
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
