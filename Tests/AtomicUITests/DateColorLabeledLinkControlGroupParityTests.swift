#if os(macOS)
import AppKit
import Foundation
import Testing
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct DateColorLabeledLinkControlGroupParityTests {
    private func items(_ view: some View, width: Double = 240, height: Double = 60) -> [DisplayListItem] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    @Test func colorPickerHugsLabelAndWellWithoutSpacer() throws {
        let all = items(ColorPicker("Color", selection: .constant(.blue)).frame(width: 180), width: 220, height: 60)
        let label = try #require(all.first {
            if case .text("Color", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        let swatch = try #require(all.first {
            if case let .control(control)? = $0.content { return control.kind == .pushButton } else { return false }
        })
        #expect(swatch.frame.x - (label.frame.x + label.size.width) < 16, "well should sit right beside the label on macOS")
    }

    @Test func labeledContentHugsLabelAndValueOnMacOS() throws {
        let all = items(LabeledContent("Versión", value: "1.0").frame(width: 180), width: 220, height: 60)
        let label = try #require(all.first {
            if case .text("Versión", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        let value = try #require(all.first {
            if case .text("1.0", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        #expect(value.frame.x - (label.frame.x + label.size.width) < 16)
    }

    /// With nothing in it, it has no bezel and no height, as in SwiftUI of macOS 15.8.3 [O: AtomicUI/Probes, `empties`].
    @Test func anEmptyControlGroupHasNoHeight() throws {
        let screen = Screen(VStack(spacing: 0) { Text("a"); ControlGroup { EmptyView() }; Text("b") }, width: 220, height: 200)
        guard let output = screen.hosting.currentDisplayListOutput,
              let list = screen.hosting.graphHost?.readWeakRootOutput(output) else { Issue.record("no drawing"); return }
        let y = Dictionary(uniqueKeysWithValues: list.items.compactMap { item -> (String, Double)? in
            guard case let .text(drawn, _, _, _, _, _, _, _, _)? = item.content else { return nil }
            return (drawn, Double(item.frame.y) + Double(item.size.height))
        })
        let a = try #require(y["a"]), b = try #require(y["b"])
        #expect(b - a < 20)
    }

    @Test func controlGroupDrawsOneBezelAndButtonsStillFire() throws {
        final class Counter: @unchecked Sendable { var clicks = 0 }
        let counter = Counter()
        let screen = Screen(ControlGroup {
            Button("Izq") { counter.clicks += 1 }
            Button("Der") { counter.clicks += 10 }
        }, width: 220, height: 60)
        let controls = screen.hosting.presentedItems.compactMap { item -> RenderControl? in
            if case let .control(control)? = item.content { return control } else { return nil }
        }
        #expect(controls.contains { $0.kind == .pullDownButton && !$0.showsIndicator })
        #expect(!controls.contains { $0.kind == .pushButton })
        try screen.click("Izq")
        try screen.click("Der")
        #expect(counter.clicks == 11)
    }

    @Test func linkUsesSystemLinkColorEvenWhenTinted() throws {
        let screen = Screen(Link("Docs", destination: URL(string: "https://example.com")!).tint(.red))
        let text = try #require(screen.hosting.presentedItems.first {
            if case .text("Docs", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        guard case let .text(_, _, _, _, _, r, g, b, _)? = text.content else {
            Issue.record("missing link text"); return
        }
        #expect(b > r + 0.5 && b > g + 0.2)
    }
}
#endif
