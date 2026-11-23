import Testing
import Foundation
import SwiftAttributeGraph
@_spi(Host) import SAGCore
import SAGUI

@Suite("SAGUIRealUIPerformanceTests")
struct SAGUIRealUIPerformanceTests {

    @MainActor
    @Test func testRealUI500RowsMountAndUpdate() throws {
        let sampleCount = 500
        let updateRounds = 30
        let clock = ContinuousClock()

        var counterState = 0
        let binding = Binding<Int>(
            get: { counterState },
            set: { counterState = $0 }
        )

        // 1. Árbol de UI equivalente en SAGUI / SAGCore
        func makeView(counter: Binding<Int>) -> some View {
            VStack(spacing: 8) {
                HStack {
                    Text("Counter: \(counter.wrappedValue)")
                    Spacer()
                    Button("Increment") {
                        counter.wrappedValue += 1
                    }
                }
                Divider()
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(0..<sampleCount, id: \.self) { i in
                            HStack {
                                Text("Row #\(i + counter.wrappedValue)")
                                Spacer()
                                Toggle("", isOn: .constant(i % 2 == 0))
                            }
                            .padding(.horizontal, 8)
                        }
                    }
                }
            }
            .frame(width: 400, height: 600)
        }

        // A. Montaje Inicial en Grafo Real de UI
        let graph = Graph()
        let root = graph.rootSubgraph

        let mountStart = clock.now
        var initialSize = LayoutSize(width: 0, height: 0)

        graph.withCurrent(root) {
            let host = GraphHost(sharedGraph: graph)
            let inputs = ViewInputs(base: GraphInputs(host: host), owner: root)
            let tree = makeView(counter: binding)
            let outputs = type(of: tree)._makeView(
                view: _GraphValue(value: graph.makeInput(tree)),
                inputs: inputs
            )

            if let comp = outputs[LayoutOutputKey.self] {
                initialSize = graph.value(of: comp).engine.size(ProposedLayoutSize(width: 400, height: 600))
            }
        }
        let mountDuration = clock.now - mountStart

        // B. Mutación de Estado y Re-renderizado / Re-layout Real
        var updateDurations: [Duration] = []
        for r in 1...updateRounds {
            let t0 = clock.now
            counterState = r
            graph.withCurrent(root) {
                let host = GraphHost(sharedGraph: graph)
                let inputs = ViewInputs(base: GraphInputs(host: host), owner: root)
                let tree = makeView(counter: binding)
                let outputs = type(of: tree)._makeView(
                    view: _GraphValue(value: graph.makeInput(tree)),
                    inputs: inputs
                )
                if let comp = outputs[LayoutOutputKey.self] {
                    _ = graph.value(of: comp).engine.size(ProposedLayoutSize(width: 400, height: 600))
                }
            }
            let dt = clock.now - t0
            updateDurations.append(dt)
        }

        let avgUpdate = updateDurations.reduce(Duration.zero, +) / updateDurations.count

        print("""
        ===============================================================
        RESULTADOS SAGUI / GRAFO PROPIO (ÁRBOL DE UI REAL COMPLETO)
        - Filas en árbol de UI: \(sampleCount)
        - Tiempo de montaje inicial y primer layout: \(mountDuration)
        - Tiempo promedio de actualización de estado y re-layout (30 rondas): \(avgUpdate)
        - Tamaño resultante: \(initialSize.width) x \(initialSize.height)
        ===============================================================
        """)

        #expect(initialSize.width == 400.0)
        #expect(initialSize.height == 600.0)
    }
}
