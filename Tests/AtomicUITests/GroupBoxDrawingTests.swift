import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor
private func items(_ view: some View) -> [DisplayListItem] {
    let hosting = NSHostingView(rootView: view)
    hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
    hosting.layout()
    hosting.layout()
    guard let output = hosting.currentDisplayListOutput,
          let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items
}

private func text(_ item: DisplayListItem) -> String? {
    if case let .text(string, _, _, _, _, _, _, _, _)? = item.content { return string } else { return nil }
}

private func isBox(_ item: DisplayListItem) -> Bool {
    if case .roundedRect? = item.content { return true } else { return false }
}

private struct Bracketed: GroupBoxStyle {
    func makeBody(configuration: GroupBoxStyleConfiguration) -> some View {
        HStack {
            Text("[")
            configuration.content
            Text("]")
        }
    }
}

@Suite(.serialized) struct GroupBoxDrawingTests {
    @MainActor
    @Test func theContentSitsInARoundedBoxBelowTheLabel() {
        let all = items(GroupBox("Ajustes") { Text("dentro") }.frame(width: 200))
        guard let box = all.first(where: isBox),
              let label = all.first(where: { text($0) == "Ajustes" }),
              let content = all.first(where: { text($0) == "dentro" }) else {
            Issue.record("missing items: \(all.map { $0.content.map { "\($0)".prefix(30) } ?? "-" })"); return
        }
        #expect(box.size.width == 200)
        #expect(label.frame.y + label.size.height <= box.frame.y)
        #expect(content.frame.x >= box.frame.x + 8)
        #expect(content.frame.y >= box.frame.y + 8)
        #expect(content.frame.y + content.size.height <= box.frame.y + box.size.height - 8)
    }

    @MainActor
    @Test func aGroupBoxWithoutALabelOnlyHasItsContent() {
        let all = items(GroupBox { Text("solo") })
        #expect(all.compactMap(text) == ["solo"])
        #expect(all.contains(where: isBox))
    }

    @MainActor
    @Test func theStyleInTheEnvironmentDrawsTheGroupBox() {
        let all = items(GroupBox("Título") { Text("x") }.groupBoxStyle(Bracketed()))
        #expect(all.compactMap(text) == ["[", "x", "]"])
    }

    @MainActor
    @Test func aLabelViewCanBeGiven() {
        let all = items(GroupBox(label: Text("Etiqueta")) { Text("y") })
        #expect(all.compactMap(text) == ["Etiqueta", "y"])
    }
}
