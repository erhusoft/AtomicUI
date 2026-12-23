#if os(macOS)
import AppKit
import AtomicRender
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

/// How the controls look in the states and the styles where the Mac draws them in another way.
@MainActor @Suite(.serialized) struct ControlLooksTests {
    private func inks<V: View>(_ screen: Screen<V>) -> [Double] {
        screen.hosting.presentedItems.compactMap {
            switch $0.content {
            case .text(_, _, _, _, _, _, _, _, let alpha)?: alpha
            case .symbol(_, _, _, _, _, let alpha, _)?: alpha
            default: nil
            }
        }
    }

    private func controls<V: View>(_ screen: Screen<V>) -> [(control: RenderControl, frame: CGRect)] {
        screen.hosting.presentedItems.compactMap {
            guard case let .control(control)? = $0.content else { return nil }
            return (control, CGRect(x: $0.frame.x, y: $0.frame.y, width: $0.size.width, height: $0.size.height))
        }
    }

    private struct Own: ButtonStyle {
        func makeBody(configuration: ButtonStyleConfiguration) -> some View { configuration.label }
    }

    // MARK: Disabled

    @Test func eachButtonStyleSaysHowItLooksWhenDisabled() {
        let full = 216 / 255.0
        func ink<S: PrimitiveButtonStyle>(_ style: S) -> Double? { inks(Screen(Button("Hola") {}.buttonStyle(style).disabled(true))).first }
        #expect(ink(.bordered) == 0.25 && ink(.borderless) == 0.25)
        // All of a plain one is drawn by half.
        #expect(Screen(Button("Hola") {}.buttonStyle(.plain).disabled(true)).hosting.presentedItems.contains {
            if case .beginOpacity(0.5)? = $0.content { true } else { false }
        })
        let own = inks(Screen(Button("Hola") {}.buttonStyle(Own()).disabled(true))).first
        #expect(abs((own ?? 0) - full) < 0.01, "the style of the app draws it as it wants")
    }

    @Test func aColorOfItsOwnIsKeptInADisabledControl() {
        for alpha in inks(Screen(Button { } label: { Label("Hola", systemImage: "star").foregroundStyle(.red) }.disabled(true))) {
            #expect(alpha == 1)
        }
    }

    // MARK: Toggles as buttons

    @Test func aToggleTakesTheStyleOfTheButtonsAroundIt() throws {
        func toggle(_ isOn: Bool) -> some View { Toggle("Hola", isOn: .constant(isOn)).toggleStyle(.button) }
        let bordered = try #require(controls(Screen(toggle(true))).first?.control)
        #expect(bordered.kind == .pushButton && bordered.isOn)
        #expect(controls(Screen(toggle(false))).first?.control.isOn == false)
        #expect(controls(Screen(toggle(true).buttonStyle(.borderless))).isEmpty)
        #expect(controls(Screen(toggle(true).buttonStyle(.plain))).isEmpty)
    }

    private struct Switch: View {
        @State private var isOn = false
        var body: some View {
            VStack {
                Toggle("Hola", isOn: $isOn).toggleStyle(.button)
                Text(isOn ? "sí" : "no")
            }
        }
    }

    @Test func aToggleAsAButtonStillTurnsOnAndOff() throws {
        let screen = Screen(Switch())
        try screen.click("Hola")
        #expect(screen.strings.contains("sí"))
        try screen.click("Hola")
        #expect(screen.strings.contains("no"))
    }

    @Test func aToggleThatIsOnShowsInAGroup() {
        func marked(_ isOn: Bool) -> Int {
            controls(Screen(ControlGroup {
                Toggle("A", isOn: .constant(isOn)).toggleStyle(.button)
                Toggle("B", isOn: .constant(false)).toggleStyle(.button)
            })).count { $0.control.isOn }
        }
        #expect(marked(false) == 0 && marked(true) == 1)
    }

    // MARK: Borderless buttons and menus

    @Test func aBorderlessButtonTakesTheTint() throws {
        func color(_ view: some View) -> (Double, Double)? {
            Screen(view).hosting.presentedItems.compactMap {
                if case let .text(_, _, _, _, _, red, _, blue, _)? = $0.content { (red, blue) } else { nil }
            }.first
        }
        let button = Button("Hola") {}.buttonStyle(.borderless)
        let plain = try #require(color(button)), tinted = try #require(color(button.tint(.red)))
        let own = try #require(color(button.tint(.red).foregroundStyle(.blue)))
        #expect(plain.0 == plain.1)
        #expect(tinted.0 > tinted.1 + 0.3)
        #expect(own.1 > own.0 + 0.3)
    }

    @Test(arguments: [(ControlSize.mini, 36.0), (.small, 46), (.regular, 54), (.large, 66)])
    func aMenuWithItsOwnActionHasTheBezelOfAGroup(size: ControlSize, width: Double) {
        let screen = Screen(Menu("Hola") { Button("Uno") {} } primaryAction: {}.fixedSize().controlSize(size))
        let measured = Double(controls(screen).first?.frame.width ?? 0)
        #expect(abs(measured - width) <= 1, "\(size)")
    }

    @Test(arguments: [(ControlSize.mini, 14.0), (.small, 16), (.regular, 18), (.large, 28)])
    func theButtonsOfAnAccessoryBarHaveTheirHeights(size: ControlSize, height: Double) {
        let press = Screen(Button("Hola") {}.buttonStyle(.accessoryBar).controlSize(size)).hosting.presentedItems.first {
            if case let .hitRegion(region)? = $0.content { region.kind == .press } else { false }
        }
        #expect(press.map { Double($0.size.height) } == height)
    }

    // MARK: Pickers

    @Test func aSegmentedPickerWithRoomToChooseTakesWhatItsTitlesNeed() {
        // The widths of the titles, and of the pickers SwiftUI makes for them.
        let regular: [([Double], Double)] = [([25, 24], 78), ([9, 24], 73), ([25, 45], 115), ([25, 24, 28], 122), ([9, 24, 38, 25], 203), ([28], 44)]
        for (titles, width) in regular { #expect(ControlSize.regular.segmentedIdealWidth(titles: titles) == width) }
        let large: [([Double], Double)] = [([25, 24], 90), ([9, 9], 59), ([25, 45], 121), ([28, 45, 38], 179), ([28], 56)]
        for (titles, width) in large { #expect(ControlSize.large.segmentedIdealWidth(titles: titles) == width) }
        #expect(ControlSize.mini.segmentedIdealWidth(titles: [18, 18]) == 55)
        #expect(ControlSize.small.segmentedIdealWidth(titles: [22, 21]) == 68)
    }

    @Test func theBoxOfACheckboxIsOnTheFirstLineOfItsTitle() throws {
        let screen = Screen(Toggle("Una opción con un título que ocupa varias líneas", isOn: .constant(true)).frame(width: 120))
        let box = try #require(controls(screen).first { $0.control.kind == .checkbox }?.frame)
        let title = try #require(screen.texts.first)
        #expect(abs(box.midY - (title.y + 8)) < 2)
    }
}
#endif
