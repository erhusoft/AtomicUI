#if os(macOS)
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// Initializers SwiftUI keeps for apps written before the ones it recommends now.
@MainActor @Suite(.serialized) struct OlderInitializerTests {
    @Test func aSectionTakesItsHeaderAndFooterAsViews() {
        let view = VStack {
            Section(header: Text("Header"), footer: Text("Footer")) { Text("Row") }
            Section(header: Text("Only header")) { Text("Second") }
            Section(footer: Text("Only footer")) { Text("Third") }
        }
        let shown = Screen(view, width: 300, height: 300).texts.map(\.string)
        #expect(shown == ["Header", "Row", "Footer", "Only header", "Second", "Third", "Only footer"])
    }

    @Test func aProgressStyleTakesATint() {
        _ = ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .red))
        _ = ProgressView(value: 0.5).progressViewStyle(LinearProgressViewStyle(tint: .red))
    }
}
#endif
