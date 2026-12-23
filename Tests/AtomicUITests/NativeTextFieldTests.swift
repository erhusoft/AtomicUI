#if os(macOS)
import Testing
import AppKit
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct NativeTextFieldTests {
    private func control<V: View>(_ kind: RenderControl.Kind, in screen: Screen<V>) throws -> (RenderControl, NSRect) {
        let item = try #require(screen.hosting.presentedItems.first { item in
            if case let .control(control)? = item.content { return control.kind == kind }
            return false
        })
        guard case let .control(control)? = item.content else { throw CancellationError() }
        return (control, NSRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height))
    }

    private func texts<V: View>(_ of: String, in screen: Screen<V>) throws -> [(fontSize: Double, alpha: Double)] {
        try screen.hosting.presentedItems.compactMap { item in
            guard case let .text(string, _, fontSize, _, _, _, _, _, alpha)? = item.content, string == of else {
                return nil
            }
            return (fontSize ?? 0, alpha)
        }
    }

    @Test func theBezelFillsTheFieldAtTheHeightOfItsControlSize() throws {
        for (size, height) in [(ControlSize.mini, 13.0), (.small, 17.0), (.regular, 21.0), (.large, 21.0)] {
            let screen = Screen(TextField("Nombre", text: .constant("")).frame(width: 180).controlSize(size))
            let (_, bezel) = try control(.textField, in: screen)
            #expect(bezel.size == NSSize(width: 180, height: height), "\(size) draws a \(height) point field")
        }
    }

    @Test func theFieldIsShorterInTheDarkAppearance() throws {
        let screen = Screen(TextField("Nombre", text: .constant("")).frame(width: 180).environment(\.colorScheme, .dark))
        let (_, bezel) = try control(.textField, in: screen)
        #expect(bezel.size == NSSize(width: 180, height: 19))
    }

    @Test func thePlaceholderIsDrawnFaintly() throws {
        let screen = Screen(TextField("Nombre", text: .constant("")).frame(width: 180))
        let prompts = try texts("Nombre", in: screen)
        #expect(prompts.count == 1)
        #expect(abs(prompts[0].alpha - 0.25) < 0.01)
    }

    @Test func aDisabledFieldKeepsTheInkOfItsPlaceholderAndHalvesTheColorOfItsText() throws {
        let empty = Screen(TextField("Nombre", text: .constant("")).foregroundStyle(.red).frame(width: 180).disabled(true))
        #expect(abs(try texts("Nombre", in: empty)[0].alpha - 0.25) < 0.01)
        let plain = Screen(TextField("Nombre", text: .constant("Ana")).frame(width: 180).disabled(true))
        #expect(abs(try texts("Ana", in: plain)[0].alpha - 0.25) < 0.01)
        let colored = Screen(TextField("Nombre", text: .constant("Ana")).foregroundStyle(.red).frame(width: 180).disabled(true))
        #expect(abs(try texts("Ana", in: colored)[0].alpha - 0.5) < 0.01)
    }

    @Test(arguments: [(9.0, 11.0, 15.0), (10, 12, 17), (11, 13, 18), (13, 16, 21), (15, 18, 23), (16, 18, 23), (20, 23, 28), (28, 33, 38)])
    func aFieldIsAsTallAsTheLinesOfAppKit(size: Double, plain: Double, bezeled: Double) {
        func height(_ view: some View) -> Double {
            Double(NSHostingView(rootView: view.font(.system(size: size)).frame(width: 180)).fittingSize.height)
        }
        #expect(height(TextField("Nombre", text: .constant("Ana")).textFieldStyle(.plain)) == plain)
        #expect(height(TextField("Nombre", text: .constant("Ana"))) == bezeled)
    }

    @Test func aFieldLikesTheSizeOfItsText() {
        // As measured in SwiftUI.
        func ideal(_ field: some View) -> CGSize { NSHostingView(rootView: field.fixedSize()).fittingSize }
        let field = TextField("Nombre", text: .constant("a"))
        #expect(ideal(field) == CGSize(width: 16, height: 21))
        #expect(ideal(field.controlSize(.small)) == CGSize(width: 15, height: 19))
        #expect(ideal(field.textFieldStyle(.plain)) == CGSize(width: 12, height: 16))
        #expect(ideal(field.textFieldStyle(.roundedBorder)) == CGSize(width: 30, height: 22))
        #expect(ideal(TextField("Nombre", text: .constant("Hg"), axis: .vertical).font(.title2)) == CGSize(width: 31, height: 25))
    }

    @Test func theTextAndThePlaceholderUseTheFontOfTheirControlSize() throws {
        let mini = Screen(TextField("Nombre", text: .constant("Ana")).frame(width: 180).controlSize(.mini))
        #expect(try texts("Ana", in: mini)[0].fontSize == 9)
        let small = Screen(TextField("Nombre", text: .constant("Ana")).frame(width: 180).controlSize(.small))
        #expect(try texts("Ana", in: small)[0].fontSize == 11)
        let regular = Screen(TextField("Nombre", text: .constant("Ana")).frame(width: 180))
        #expect(try texts("Ana", in: regular)[0].fontSize == 13)
    }

    @Test func aDisabledFieldDisablesItsBezel() throws {
        let screen = Screen(TextField("Nombre", text: .constant("Ana")).disabled(true).frame(width: 180))
        let (bezel, _) = try control(.textField, in: screen)
        #expect(bezel.isEnabled == false)
    }

    @Test func theSquareStyleKeepsTheSunkenBezelAndThePlainDrawsNone() throws {
        let square = Screen(TextField("Nombre", text: .constant("Ana")).textFieldStyle(.squareBorder).frame(width: 180))
        let (bezel, frame) = try control(.textField, in: square)
        #expect(frame.height == 21 && bezel.isEnabled)
        let plain = Screen(TextField("Nombre", text: .constant("Ana")).textFieldStyle(.plain).frame(width: 180))
        let fields = plain.hosting.presentedItems.filter {
            if case .control? = $0.content { return true }
            return false
        }
        #expect(fields.isEmpty)
    }

    @Test func theRoundedBorderStyleRoundsTheBezel() throws {
        let screen = Screen(TextField("Nombre", text: .constant("Ana")).textFieldStyle(.roundedBorder).frame(width: 180))
        let (_, bezel) = try control(.textFieldRounded, in: screen)
        #expect(bezel.size == NSSize(width: 180, height: 22))
    }

    @Test func theLabelNeverSitsBesideTheFieldOnTheMac() throws {
        let screen = Screen(TextField("Nombre", text: .constant("Ana"), prompt: Text("Nombre")).frame(width: 220))
        // The label is only for accessibility: the field takes the whole width and shows just its text.
        #expect(screen.strings == ["Ana"])
        let (_, bezel) = try control(.textField, in: screen)
        #expect(bezel.size.width == 220)
    }

    @Test func clickingTheFieldFocusesItForTyping() throws {
        let screen = Screen(TextField("Nombre", text: .constant("Ana")).frame(width: 180))
        let (_, bezel) = try control(.textField, in: screen)
        #expect(screen.hosting.graphHost?.hasKeyboardFocus != true)
        screen.click(x: bezel.maxX - 10, y: bezel.midY)
        #expect(screen.hosting.graphHost?.hasKeyboardFocus == true)
    }

    @Test func focusingThroughTheKeyboardSelectsWhatTheFieldHolds() throws {
        struct Field: View {
            @FocusState private var focused: Bool
            @State private var text = "Ana"
            var body: some View {
                TextField("Nombre", text: $text)
                    .focused($focused)
                    .onAppear { focused = true }
                    .frame(width: 180)
            }
        }
        let screen = Screen(Field())
        // The highlight behind the selected text, wider than a cursor.
        func selectionWidth() -> Double {
            screen.hosting.presentedItems.reduce(0.0) {
                if case let .fillRect(red, _, blue, alpha)? = $1.content, alpha > 0.2, blue > red,
                   $1.size.width > $0 { return $1.size.width }
                return $0
            }
        }
        // The keyboard focus selects everything the field holds.
        #expect(selectionWidth() > 20)
        // A click still places the cursor where it hit, without keeping the selection.
        screen.click(x: 90, y: 10)
        #expect(selectionWidth() == 0)
    }

    @Test func theTintTakesThePlaceOfTheAccentBehindSelectedText() throws {
        struct Field: View {
            @FocusState private var focused: Bool
            var body: some View {
                TextField("Nombre", text: .constant("Ana"))
                    .focused($focused)
                    .onAppear { focused = true }
                    .tint(.red)
                    .frame(width: 180)
            }
        }
        let screen = Screen(Field())
        // The selection is the tint washed out over white, not the accent blue.
        let selection = screen.hosting.presentedItems.compactMap { item -> (Double, Double, Double)? in
            if case let .fillRect(red, green, blue, alpha)? = item.content, alpha > 0.2,
               item.size.width > 20, red > blue { return (red, green, blue) }
            return nil
        }.first
        let washed = try #require(selection)
        #expect(abs(washed.0 - 1) < 0.02 && abs(washed.1 - 0.7694) < 0.02 && abs(washed.2 - 0.7565) < 0.02)
    }
}
#endif
