#if os(macOS)
import AppKit
import Testing
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct LabelUnavailableFormSectionTabParityTests {
    private func items(_ view: some View, width: Double = 240, height: Double = 120) -> [DisplayListItem] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    @Test func contentUnavailableViewDrawsLargeBoldTitleWithoutIconOnMacOS() throws {
        let all = items(
            ContentUnavailableView("Sin resultados", systemImage: "magnifyingglass", description: Text("Intenta otra búsqueda.")),
            width: 260, height: 140
        )
        let title = try #require(all.first {
            if case .text("Sin resultados", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        guard case let .text(_, _, fontSize, isBold, _, _, _, _, alpha)? = title.content else {
            Issue.record("missing title text"); return
        }
        #expect(fontSize >= 24 && isBold && alpha <= 0.6)
        #expect(!all.contains { if case .symbol? = $0.content { true } else { false } })
    }

    @Test func sectionAlignsHeaderAndContentLeadingWithoutExtraGap() throws {
        let all = items(VStack(alignment: .leading) { Section("Encabezado") { Text("Fila") } }.frame(width: 180), width: 220, height: 60)
        let header = try #require(all.first {
            if case .text("Encabezado", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        let row = try #require(all.first {
            if case .text("Fila", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        })
        #expect(abs(header.frame.x - row.frame.x) < 0.5)
        #expect(abs(row.frame.y - (header.frame.y + header.size.height)) < 0.5)
    }

    @Test func formHonorsGroupedAndColumnsStyles() {
        let grouped = items(Form { Section("General") { Text("Uno"); Text("Dos") } }.formStyle(.grouped))
        #expect(grouped.contains { if case .roundedRect? = $0.content { true } else { false } })
        #expect(grouped.contains { if case .fillRect? = $0.content { true } else { false } })

        let columns = items(Form { Section("General") { Text("Uno"); Text("Dos") } }.formStyle(.columns))
        #expect(!columns.contains { if case .roundedRect? = $0.content { true } else { false } })
    }

    @Test func tabViewDrawsNativeSegmentedStripAndContentPane() throws {
        let all = items(TabView {
            Text("Página 1").tabItem { Text("Uno") }
            Text("Página 2").tabItem { Text("Dos") }
        }.frame(width: 220, height: 100))
        #expect(all.contains {
            if case let .control(control)? = $0.content {
                return control.kind == .segmentedPicker && control.segments == 2 && control.selectedSegment == 0
            }
            return false
        })
        #expect(all.contains { if case .roundedRect? = $0.content { true } else { false } })
    }
}
#endif
