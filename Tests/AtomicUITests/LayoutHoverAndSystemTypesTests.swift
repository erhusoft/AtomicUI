import Foundation
import Testing
@testable import AtomicUI
import AtomicCore

@Suite("Layout, Hover, Immersion and System Types Tests")
@MainActor
struct LayoutHoverAndSystemTypesTests {

    @Test("AttributedTextSelection range and properties")
    func testAttributedTextSelection() {
        let text = AttributedString("Hello world")
        let end = text.characters.index(text.startIndex, offsetBy: 5)
        let selection = AttributedTextSelection(range: text.startIndex..<end)
        #expect(selection.indices(in: text) == .ranges(RangeSet(text.startIndex..<end)))
        #expect(AttributedTextSelection().indices(in: text) == .insertionPoint(text.endIndex))
    }

    @Test("GlassButtonStyle and GlassProminentButtonStyle")
    @MainActor
    func testGlassButtonStyles() {
        let glass = GlassButtonStyle()
        let glassProminent = GlassProminentButtonStyle()
        let config = ButtonStyleConfiguration(
            isPressed: false,
            label: ButtonStyleConfiguration.Label(Text("Click"))
        )
        let _ = glass.makeBody(configuration: config)
        let _ = glassProminent.makeBody(configuration: config)
        #expect(type(of: glass) == GlassButtonStyle.self)
        #expect(type(of: glassProminent) == GlassProminentButtonStyle.self)
    }

    @Test("GridLayout structure and properties")
    func testGridLayout() {
        let grid = GridLayout(horizontalSpacing: 8, verticalSpacing: 12)
        #expect(grid.horizontalSpacing == 8)
        #expect(grid.verticalSpacing == 12)
    }

    @Test("Hover effect types: HoverEffect, GroupHoverEffect, HighlightHoverEffect, HoverEffectGroup, HoverEffectPhaseOverride")
    func testHoverEffects() {
        let hover = HoverEffect.automatic
        #expect(hover == .automatic)
        #expect(HoverEffect.highlight == .highlight)
        #expect(HoverEffect.lift == .lift)

        let groupHover = GroupHoverEffect()
        #expect(type(of: groupHover) == GroupHoverEffect.self)

        let highlightHover = HighlightHoverEffect()
        #expect(type(of: highlightHover) == HighlightHoverEffect.self)

        let group = HoverEffectGroup()
        #expect(type(of: group) == HoverEffectGroup.self)

        let override = HoverEffectPhaseOverride(isActive: true)
        #expect(override.isActive == true)
    }

    @Test("HSplitView, HelpLink and HandGestureShortcut")
    @MainActor
    func testSplitAndShortcutViews() {
        let split = HSplitView {
            Text("Left")
            Text("Right")
        }
        let _ = split.body

        let help = HelpLink {
            Text("Help")
        }
        let _ = help.body

        let shortcut = HandGestureShortcut.primaryAction
        #expect(shortcut == .primaryAction)
    }

    @Test("Immersion types: ImmersionChangeContext, ImmersiveContentBrightness, ImmersiveEnvironmentBehavior, ImmersiveSpaceViewContent")
    func testImmersionTypes() {
        let ctx = ImmersionChangeContext(targetImmersionLevel: 0.8)
        #expect(ctx.targetImmersionLevel == 0.8)

        let brightness = ImmersiveContentBrightness(amount: 1.2)
        #expect(brightness.amount == 1.2)
        #expect(ImmersiveContentBrightness.automatic.amount == 1.0)

        let behavior = ImmersiveEnvironmentBehavior.automatic
        #expect(behavior == .automatic)

        let spaceContent = ImmersiveSpaceViewContent(id: "space1")
        #expect(spaceContent.id == "space1")
    }

    @Test("IndexedIdentifierCollection collection")
    func testIndexedIdentifierCollection() {
        let col = IndexedIdentifierCollection(base: ["one", "two", "three"], id: \.self)
        #expect(col.count == 3)
        #expect(col[0].id == "one")
        #expect(col[2].id == "three" && col[2].index == 2)
    }

    @Test("InterfaceOrientation enum values and properties")
    func testInterfaceOrientation() {
        let portrait = InterfaceOrientation.portrait
        #expect(portrait.isPortrait == true)
        #expect(portrait.isLandscape == false)

        let landscapeLeft = InterfaceOrientation.landscapeLeft
        #expect(landscapeLeft.isLandscape == true)
        #expect(landscapeLeft.isPortrait == false)
    }

    @Test("ItemProviderTableRowModifier structure")
    func testItemProviderTableRowModifier() {
        struct Item: Identifiable { let id: Int }
        let row = TableRow(Item(id: 1)).itemProvider { nil }
        #expect(row._tableRows().first?.decorations.count == 1)
    }

    @Test("KeyEquivalent and standard keys")
    func testKeyEquivalent() {
        let escape = KeyEquivalent.escape
        let returnKey = KeyEquivalent.return
        let tab = KeyEquivalent.tab
        let space = KeyEquivalent.space
        let custom = KeyEquivalent("a")

        #expect(escape.character == "\u{1b}")
        #expect(returnKey.character == "\r")
        #expect(tab.character == "\t")
        #expect(space.character == " ")
        #expect(custom.character == "a")
    }
}
