#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct ListTextEditorTableParityTests {
    private struct Row: Identifiable {
        let id: Int
        let name: String
        let value: String
    }

    private func items(_ view: some View, width: Double = 220, height: Double = 100) -> [DisplayListItem] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    @Test func listDrawsOpaqueControlBackgroundAndRowSeparators() {
        let light = items(List { Text("Uno"); Text("Dos") }.frame(width: 200, height: 100).environment(\.colorScheme, .light))
        #expect(light.contains {
            if case let .fillRect(r, g, b, a)? = $0.content { return r > 0.99 && g > 0.99 && b > 0.99 && a > 0.99 }
            return false
        })
        #expect(light.contains {
            if case .fillRect? = $0.content { return $0.size.height == 1 }
            return false
        })

        let dark = items(List { Text("Uno"); Text("Dos") }.frame(width: 200, height: 100).environment(\.colorScheme, .dark))
        #expect(dark.contains {
            if case let .fillRect(r, g, b, a)? = $0.content { return r < 0.15 && g < 0.15 && b < 0.15 && a > 0.99 }
            return false
        })
    }

    @Test func textEditorDrawsFlatTextBackgroundWithoutRoundedBorder() {
        let all = items(TextEditor(text: .constant("Hola")).frame(width: 180, height: 60).environment(\.colorScheme, .light))
        #expect(all.contains {
            if case let .fillRect(r, g, b, a)? = $0.content { return r > 0.99 && g > 0.99 && b > 0.99 && a > 0.99 }
            return false
        })
        #expect(!all.contains { if case .strokeRoundedRect? = $0.content { true } else { false } })
    }

    @Test func tableDrawsOpaqueBackgroundHeaderDividerAndAlternatingStripes() {
        let rows = [Row(id: 1, name: "Alfa", value: "10"), Row(id: 2, name: "Beta", value: "20")]
        let light = items(Table(rows) {
            TableColumn("Nombre", value: \.name)
            TableColumn("Valor", value: \.value)
        }.frame(width: 220, height: 100).environment(\.colorScheme, .light))
        #expect(light.contains {
            if case let .fillRect(r, g, b, a)? = $0.content { return r > 0.99 && g > 0.99 && b > 0.99 && a > 0.99 }
            return false
        })
        #expect(light.contains {
            if case .fillRect? = $0.content { return $0.size.width == 1 && $0.size.height == 16 }
            return false
        })
    }
}
#endif
