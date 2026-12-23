#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct SettingsOutlineGridParityTests {
    private struct Node: Identifiable {
        let id: Int
        let name: String
        var children: [Node]? = nil
    }

    @Test func settingsLinkShowsGearSymbolAndLabel() {
        let screen = Screen(SettingsLink())
        #expect(screen.strings.contains("Settings\u{2026}"))
        #expect(screen.hosting.presentedItems.contains {
            if case let .symbol(name, _, _, _, _, _, _)? = $0.content { return name == "gear" }
            return false
        })
    }

    @Test func outlineGroupRendersDisclosureGroupsForBranchesAndExpandsChildren() throws {
        let tree = [
            Node(id: 1, name: "Carpeta", children: [Node(id: 2, name: "Archivo")]),
            Node(id: 3, name: "Notas"),
        ]
        let screen = Screen(OutlineGroup(tree, children: \.children) { Text($0.name) }.frame(width: 180), width: 220, height: 120)
        #expect(screen.strings.contains("Carpeta"))
        #expect(screen.strings.contains("Notas"))
        #expect(!screen.strings.contains("Archivo"))
        try screen.click("Carpeta")
        screen.settle()
        #expect(screen.strings.contains("Archivo"))
    }
}
#endif
