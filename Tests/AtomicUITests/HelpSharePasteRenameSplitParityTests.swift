#if os(macOS)
import AppKit
import Foundation
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct HelpSharePasteRenameSplitParityTests {
    private func items(_ view: some View, width: Double = 220, height: Double = 80) -> [DisplayListItem] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    @Test func helpLinkDrawsCircularQuestionButtonAndRunsAction() throws {
        final class Flag: @unchecked Sendable { var tapped = false }
        let flag = Flag()
        let screen = Screen(HelpLink(action: { flag.tapped = true }), width: 100, height: 60)
        #expect(screen.strings.contains("?"))
        #expect(screen.hosting.presentedItems.contains { if case .ellipse? = $0.content { true } else { false } })
        try screen.click("?")
        #expect(flag.tapped)
    }

    @Test func sharePasteAndRenameButtonsShowSystemSymbols() {
        let share = items(ShareLink(item: URL(string: "https://example.com")!))
        #expect(share.contains {
            if case let .symbol(name, _, _, _, _, _, _)? = $0.content { return name == "square.and.arrow.up" }
            return false
        })

        let paste = items(PasteButton(payloadType: String.self) { _ in })
        #expect(paste.contains {
            if case let .symbol(name, _, _, _, _, _, _)? = $0.content { return name == "doc.on.clipboard" }
            return false
        })

        let rename = items(RenameButton())
        #expect(rename.contains {
            if case let .symbol(name, _, _, _, _, _, _)? = $0.content { return name == "pencil" }
            return false
        })
    }

    @Test func hSplitAndVSplitViewsInsertOrientationMatchedDividers() throws {
        let h = items(HSplitView {
            Text("A").frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("B").frame(maxWidth: .infinity, maxHeight: .infinity)
        }.frame(width: 200, height: 60))
        let vLine = try #require(h.first { if case .fillRect? = $0.content { return true } else { return false } })
        #expect(vLine.size.width == 1 && vLine.size.height == 60)

        let v = items(VSplitView {
            Text("A").frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("B").frame(maxWidth: .infinity, maxHeight: .infinity)
        }.frame(width: 200, height: 80))
        let hLine = try #require(v.first { if case .fillRect? = $0.content { return true } else { return false } })
        #expect(hLine.size.width == 200 && hLine.size.height == 1)
    }
}
#endif
