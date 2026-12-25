#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// The settings that change how controls look and behave, as SwiftUI does on the Mac.
@MainActor @Suite(.serialized) struct ControlSettingsTests {
    private final class Count { var value = 0 }

    private func button(_ behavior: ButtonRepeatBehavior, _ count: Count) -> GraphHost {
        let screen = Screen(Button { count.value += 1 } label: { Color.red }.buttonStyle(.plain).buttonRepeatBehavior(behavior),
                            width: 100, height: 100)
        screens.append(screen.hosting)
        return screen.hosting.graphHost!
    }
    private let screens = Holder()
    private final class Holder { var all: [Any] = []; func append(_ one: Any) { all.append(one) } }

    private let inside = LayoutPoint(x: 50, y: 50), outside = LayoutPoint(x: 150, y: 50)

    @Test func aButtonRepeatsWhileItIsHeld() {
        let count = Count(), host = button(.enabled, count)
        _ = host.send(.down(inside, time: 10))
        #expect(count.value == 0 && host.longPressDeadline == 10.4)
        _ = host.advanceLongPress(at: 10.39)
        #expect(count.value == 0)
        _ = host.advanceLongPress(at: 10.4)
        _ = host.advanceLongPress(at: 10.48)
        #expect(count.value == 2)
        // Out of it nothing runs, and back in it waits again.
        _ = host.send(.move(outside, time: 10.5))
        #expect(host.longPressDeadline == nil)
        _ = host.send(.move(inside, time: 11))
        #expect(host.longPressDeadline == 11.4)
        // The release is not another one.
        _ = host.send(.up(inside, time: 11.1))
        #expect(count.value == 2 && host.longPressDeadline == nil)
        _ = host.send(.down(inside, time: 12))
        _ = host.send(.up(inside, time: 12.1))
        #expect(count.value == 3)
    }

    @Test func otherButtonsRunOnce() {
        for behavior in [ButtonRepeatBehavior.automatic, .disabled] {
            let count = Count(), host = button(behavior, count)
            _ = host.send(.down(inside, time: 0))
            #expect(host.longPressDeadline == nil)
            _ = host.advanceLongPress(at: 3)
            #expect(count.value == 0)
            _ = host.send(.up(inside, time: 3))
            #expect(count.value == 1)
        }
    }

    @Test func controlsTakeTheClickThatActivatesTheirWindow() {
        func takes(_ view: some View) -> Bool {
            let screen = Screen(view, width: 100, height: 40)
            return screen.hosting.graphHost!.allowsWindowActivation(at: LayoutPoint(x: 50, y: 20))
        }
        #expect(takes(Button("A long title") {}) && takes(Button("A long title") {}.buttonStyle(.plain)))
        #expect(takes(Slider(value: .constant(0.5))) && takes(TextField("", text: .constant("a"))))
        #expect(takes(Menu("A long title") { Button("a") {} }))
        #expect(takes(Picker("", selection: .constant(1)) { Text("A long title").tag(1) }.labelsHidden()))
        #expect(!takes(Color.red.onTapGesture {}) && !takes(Text("A long title")) && !takes(TextEditor(text: .constant("a"))))
        #expect(!takes(Button("A long title") {}.allowsWindowActivationEvents(false)))
    }

    @Test func labelsAreHiddenByTheInnermostSettingOrByAnyThatHidesThemAll() {
        func isShown(_ view: some View) -> Bool { Screen(view).strings.contains("Label") }
        let toggle = Toggle("Label", isOn: .constant(true))
        #expect(isShown(toggle.labelsVisibility(.visible).labelsVisibility(.hidden)))
        #expect(isShown(toggle.labelsVisibility(.automatic).labelsVisibility(.hidden)))
        #expect(!isShown(toggle.labelsVisibility(.hidden).labelsVisibility(.visible)))
        #expect(!isShown(toggle.labelsVisibility(.visible).labelsHidden()))
        #expect(!isShown(toggle.labelsHidden().labelsVisibility(.visible)))
        var values = EnvironmentValues()
        #expect(values.labelsVisibility == .automatic)
        values.labelsVisibility = .visible
        #expect(values.labelsVisibility == .visible && !values.labelsHidden)
    }

    @Test func aBadgeOfDecreasedProminenceHasNothingAround() throws {
        func badge(_ prominence: BadgeProminence) throws -> (size: Double?, x: Double) {
            let screen = Screen(List { Text("a").badge(7) }.badgeProminence(prominence))
            let item = try #require(screen.hosting.presentedItems.first { if case .text("7", _, _, _, _, _, _, _, _)? = $0.content { true } else { false } })
            guard case let .text(_, _, size, _, _, _, _, _, _)? = item.content else { return (nil, 0) }
            return (size, item.frame.x + item.size.width)
        }
        let standard = try badge(.standard), increased = try badge(.increased), decreased = try badge(.decreased)
        #expect(standard == increased && standard.size == 11 && decreased.size == 13)
        #expect(decreased.x > standard.x)
    }

    @Test func aLinkIsAllOfTheRowOfAForm() throws {
        func form(_ visibility: Visibility) -> Screen<some View> {
            Screen(NavigationStack {
                Form { NavigationLink("Go") { Text("Arrived") } }.formStyle(.grouped).navigationLinkIndicatorVisibility(visibility)
            }, width: 300, height: 200)
        }
        func arrows(_ screen: Screen<some View>) -> Int {
            screen.hosting.presentedItems.count { if case .symbol("chevron.forward", _, _, _, _, _, _)? = $0.content { true } else { false } }
        }
        let screen = form(.automatic)
        #expect(arrows(screen) == 1 && arrows(form(.visible)) == 1 && arrows(form(.hidden)) == 0)
        // Far from the title.
        screen.click(x: 200, y: 38)
        screen.settle()
        #expect(screen.strings.contains("Arrived"))
    }
}
#endif
