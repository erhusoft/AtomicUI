import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@Suite(.serialized) struct TextMeasurementTests {
    @MainActor
    private func texts<V: View>(_ view: V) -> [(String, NSRect)] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items.compactMap {
            guard case let .text(string, _, _, _, _, _, _, _, _)? = $0.content else { return nil }
            return (string, NSRect(x: $0.frame.x, y: $0.frame.y, width: $0.size.width, height: $0.size.height))
        }
    }

    @MainActor
    @Test func aTextIsAsWideAsItIsDrawn() throws {
        for (view, font) in [
            (Text("Wide WWW iii"), NSFont.systemFont(ofSize: 16)),
            (Text("Wide WWW iii").bold(), NSFont.systemFont(ofSize: 16, weight: .bold)),
            (Text("Wide WWW iii").font(.system(size: 30)), NSFont.systemFont(ofSize: 30)),
        ] {
            let width = try #require(texts(view).first).1.width
            let drawn = ("Wide WWW iii" as NSString).size(withAttributes: [.font: font]).width
            #expect(abs(width - drawn) < 1.5)
        }
    }

    @MainActor
    @Test func theLabelOfATextFieldDoesNotCoverWhatIsTyped() throws {
        let drawn = texts(TextField("Name", text: .constant("Ana")))
        let label = try #require(drawn.first { $0.0 == "Name" }).1
        let typed = try #require(drawn.first { $0.0 == "Ana" }).1
        let width = ("Name" as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 16)]).width
        #expect(typed.minX >= label.minX + width + 7)
    }
}
