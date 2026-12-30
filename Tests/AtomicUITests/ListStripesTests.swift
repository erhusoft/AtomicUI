#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// Which rows of a list are marked when every other one is, as measured in SwiftUI.
@MainActor @Suite(.serialized) struct ListStripesTests {
    /// The rows that are marked, by what is written in them.
    private func marked(_ list: some View) -> String {
        let stage = Stage(list.listStyle(.inset(alternatesRowBackgrounds: true)).environment(\.colorScheme, .light),
                          width: 160, height: 420)
        let stripes = stage.hosting.presentedItems.compactMap { item -> ClosedRange<Double>? in
            guard item.size.width == 140, item.size.height == 24 else { return nil }
            switch item.content {
            case .path(_, _, _, _, let alpha, _, _, _)? where alpha > 0: break
            case .roundedRect(_, _, _, _, let alpha)? where alpha > 0: break
            default: return nil
            }
            return item.frame.y...(item.frame.y + item.size.height)
        }
        return stage.hosting.presentedItems.compactMap { item -> String? in
            guard case let .text(string, _, _, _, _, _, _, _, _)? = item.content else { return nil }
            return stripes.contains { $0.contains(item.frame.y + item.size.height / 2) } ? string : nil
        }.joined()
    }

    private func rows(_ names: String) -> some View { ForEach(names.map(String.init), id: \.self) { Text($0) } }

    @Test func everyOtherRowIsMarked() {
        #expect(marked(List { rows("abcd") }) == "bd")
    }

    @Test func theFirstRowOfALaterSectionIsMarked() {
        #expect(marked(List { Section { rows("ab") }; Section { rows("cd") } }) == "bc")
        #expect(marked(List { rows("x"); Section { rows("ab") } }) == "a")
        #expect(marked(List { Section { rows("a") }; Section { rows("c") }; Section { rows("e") } }) == "ce")
    }

    @Test func aHeaderHasNoPlaceAmongThem() {
        #expect(marked(List { Section { rows("ab") } header: { Text("H") } }) == "b")
        #expect(marked(List {
            Section { rows("ab") } header: { Text("H") }
            Section { rows("cd") } header: { Text("I") }
        }) == "bc")
    }

    @Test func rowsAfterASectionGoOnWithIt() {
        #expect(marked(List { Section { rows("ab") } header: { Text("H") }; rows("xy"); Section { rows("c") } }) == "byc")
    }
}
#endif
