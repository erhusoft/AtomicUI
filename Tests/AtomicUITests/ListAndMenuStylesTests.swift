import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("List, Menu, and MenuBarExtra Styles Tests")
@MainActor
struct ListAndMenuStylesTests {

    // 1. ListStyle implementations
    @Test("ListStyle implementations and view modifier")
    func listStyleBasics() {
        let plain = PlainListStyle()
        let bordered = BorderedListStyle()
        let grouped = GroupedListStyle()
        let inset = InsetListStyle()
        let insetGrouped = InsetGroupedListStyle()
        let sidebar = SidebarListStyle()
        let carousel = CarouselListStyle()
        let elliptical = EllipticalListStyle()
        let defaultStyle = DefaultListStyle()

        #expect(type(of: plain) == PlainListStyle.self)
        #expect(type(of: bordered) == BorderedListStyle.self)
        #expect(type(of: grouped) == GroupedListStyle.self)
        #expect(type(of: inset) == InsetListStyle.self)
        #expect(type(of: insetGrouped) == InsetGroupedListStyle.self)
        #expect(type(of: sidebar) == SidebarListStyle.self)
        #expect(type(of: carousel) == CarouselListStyle.self)
        #expect(type(of: elliptical) == EllipticalListStyle.self)
        #expect(type(of: defaultStyle) == DefaultListStyle.self)

        let list = List { Text("Item 1") }.listStyle(.insetGrouped)
        #expect(list != nil)
    }

    // 2. MenuStyle implementations
    @Test("MenuStyle implementations and view modifier")
    func menuStyleBasics() {
        let defaultStyle = DefaultMenuStyle()
        let buttonMenu = ButtonMenuStyle()
        let borderedButton = BorderedButtonMenuStyle()
        let borderlessButton = BorderlessButtonMenuStyle()

        let config = MenuStyleConfiguration(label: AnyView(Text("Options")), content: AnyView(Text("Actions")))
        #expect(type(of: defaultStyle.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: buttonMenu.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: borderedButton.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: borderlessButton.makeBody(configuration: config)) == AnyView.self)

        let menu = Menu("Options") { Button("Action") {} }.menuStyle(.borderedButton)
        #expect(menu != nil)
    }

    // 3. MenuButtonStyle implementations
    @Test("MenuButtonStyle implementations")
    func menuButtonStyleBasics() {
        let defaultBtnStyle = DefaultMenuButtonStyle()
        let borderlessBtn = BorderlessButtonMenuButtonStyle()
        let pullDown = PullDownMenuButtonStyle()
        let borderlessPullDown = BorderlessPullDownMenuButtonStyle()

        #expect(type(of: defaultBtnStyle) == DefaultMenuButtonStyle.self)
        #expect(type(of: borderlessBtn) == BorderlessButtonMenuButtonStyle.self)
        #expect(type(of: pullDown) == PullDownMenuButtonStyle.self)
        #expect(type(of: borderlessPullDown) == BorderlessPullDownMenuButtonStyle.self)
    }

    // 4. MenuBarExtraStyle implementations
    @Test("MenuBarExtraStyle implementations")
    func menuBarExtraStyleBasics() {
        let automatic = AutomaticMenuBarExtraStyle()
        let window = WindowMenuBarExtraStyle()
        let pullDown = PullDownMenuBarExtraStyle()

        #expect(type(of: automatic) == AutomaticMenuBarExtraStyle.self)
        #expect(type(of: window) == WindowMenuBarExtraStyle.self)
        #expect(type(of: pullDown) == PullDownMenuBarExtraStyle.self)
    }
}
