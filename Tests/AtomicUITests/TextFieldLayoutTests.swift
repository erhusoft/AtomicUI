import Testing
import AtomicGraph
@_spi(Host) @testable import AtomicCore
@testable import AtomicUI

@Suite(.serialized)
@MainActor
struct TextFieldLayoutTests {
    @Test func aTextFieldTakesTheProposedWidth() {
        let host = GraphHost(sharedGraph: Graph())
        var outputs: ViewOutputs?
        host.onInstantiateOutputs = { h in
            let view = TextField("Name", text: .constant("")).frame(width: 300)
            outputs = h.makeRootView(view) { value, inputs in type(of: view)._makeView(view: value, inputs: inputs) }
        }
        host.instantiateIfNeeded()
        host.render(at: Time(seconds: 0)) { _ in }
        let items = withExtendedLifetime(host) { outputs?[DisplayListOutputKey.self]?.value.items ?? [] }
        #expect(items.map { $0.frame.x + $0.size.width }.max() == 300)
    }
}
