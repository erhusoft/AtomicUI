import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Navigation, Links, Shortcuts, and Gesture Types Tests")
@MainActor
struct NavigationShortcutsAndGesturesTests {

    @Test("KeyPress and KeyboardShortcut")
    func testKeyPressAndKeyboardShortcut() {
        let shortcut = KeyboardShortcut(KeyEquivalent("k"), modifiers: [.command, .shift])
        #expect(shortcut.key == KeyEquivalent("k"))
        #expect(shortcut.modifiers.contains(.command))
        #expect(shortcut.modifiers.contains(.shift))

        let defaultShortcut = KeyboardShortcut.defaultAction
        #expect(defaultShortcut.key == .return)

        let cancelShortcut = KeyboardShortcut.cancelAction
        #expect(cancelShortcut.key == .escape)

        let press = KeyPress(phase: .down, key: KeyEquivalent("a"), characters: "a", modifiers: .command)
        #expect(press.key == KeyEquivalent("a"))
        #expect(press.phase == .down)
    }

    @Test("LabeledContent and LabeledToolbarItemGroupContent")
    @MainActor
    func testLabeledContents() {
        let content1 = LabeledContent("Username", value: "john_doe")
        let _ = content1.body

        let content2 = LabeledContent {
            Text("Value")
        } label: {
            Text("Label")
        }
        let _ = content2.body

        let groupContent = LabeledToolbarItemGroupContent(label: AnyView(Text("Tools")), content: AnyView(Button("Action") {}))
        #expect(type(of: groupContent) == LabeledToolbarItemGroupContent.self)
    }

    @Test("LiftHoverEffect and LimitedAvailabilityConfiguration")
    func testHoverAndLimitedConfig() {
        let effect = LiftHoverEffect()
        #expect(type(of: effect) == LiftHoverEffect.self)

        let config = LimitedAvailabilityConfiguration()
        #expect(type(of: config) == LimitedAvailabilityConfiguration.self)
    }

    @Test("Link and LinkButtonStyle and LinkShapeStyle")
    @MainActor
    func testLinkAndStyles() {
        let url = URL(string: "https://example.com")!
        let link = Link("Example", destination: url)
        let _ = link.body

        let linkWithLabel = Link(destination: url) {
            Image("globe")
        }
        let _ = linkWithLabel.body

        let style = LinkButtonStyle()
        let config = ButtonStyleConfiguration(isPressed: false, label: ButtonStyleConfiguration.Label(Text("Link")))
        let _ = style.makeBody(configuration: config)

        let shapeStyle = LinkShapeStyle()
        #expect(type(of: shapeStyle) == LinkShapeStyle.self)
    }

    @Test("ListItemTint and ListSectionSpacing")
    func testListStylingTypes() {
        let tint = ListItemTint.fixed(.blue)
        #expect(tint != nil)

        let spacing = ListSectionSpacing.custom(16)
        #expect(spacing != nil)
    }

    @Test("MagnificationGesture and MagnifyGesture")
    @MainActor
    func testMagnificationGestures() {
        let mag = MagnificationGesture(minimumScaleDelta: 0.1)
        #expect(mag.minimumScaleDelta == 0.1)

        let magnify = MagnifyGesture(minimumScaleDelta: 0.05)
        #expect(magnify.minimumScaleDelta == 0.05)
    }

    @Test("MenuBarExtra and MenuButton and MenuOrder")
    @MainActor
    func testMenuAndMenuBarExtra() {
        let menuBar = MenuBarExtra("App", systemImage: "star") {
            Button("Item") {}
        }
        let _ = menuBar.body

        let menuButton = MenuButton(label: Text("Options")) {
            Button("Choice 1") {}
        }
        let _ = menuButton.body

        let order = MenuOrder.priority
        #expect(order == .priority)
        #expect(MenuOrder.fixed == .fixed)
    }

    @Test("NSApplicationDelegateAdaptor, NSHostingBridgingOptions, and SizingOptions")
    func testAppKitBridgeTypes() {
        final class DummyDelegate: NSObject {}
        let adaptor = NSApplicationDelegateAdaptor(DummyDelegate.self)
        #expect(adaptor.wrappedValue is DummyDelegate)

        var bridgingOptions: NSHostingSceneBridgingOptions = []
        bridgingOptions.insert(.sceneHierarchy)
        #expect(bridgingOptions.contains(.sceneHierarchy))

        var sizingOptions: NSHostingSizingOptions = []
        sizingOptions.insert(.minSize)
        #expect(sizingOptions.contains(.minSize))
    }

    @Test("NavigationBarItem and NavigationLinkPickerStyle")
    func testNavigationBarAndPickerStyle() {
        let item = NavigationBarItem(title: "Title")
        #expect(item.title == "Title")

        let style = NavigationLinkPickerStyle()
        #expect(type(of: style) == NavigationLinkPickerStyle.self)
    }

    @Test("NavigationPath and NavigationView and NavigationSplitViewColumn and OnInsertTableRowModifier")
    @MainActor
    func testNavigationPathAndViews() {
        var path = NavigationPath()
        #expect(path.isEmpty)
        #expect(path.count == 0)

        path.append("Screen1")
        path.append(42)
        #expect(path.count == 2)
        #expect(!path.isEmpty)

        path.removeLast()
        #expect(path.count == 1)

        let navView = NavigationView {
            Text("Master")
            Text("Detail")
        }
        let _ = navView.body

        let column = NavigationSplitViewColumn.sidebar
        #expect(column == .sidebar)
        #expect(NavigationSplitViewColumn.content == .content)
        #expect(NavigationSplitViewColumn.detail == .detail)

        let onInsert = OnInsertTableRowModifier()
        #expect(type(of: onInsert) == OnInsertTableRowModifier.self)
    }
}
