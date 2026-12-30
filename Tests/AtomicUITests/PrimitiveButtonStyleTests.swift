#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class Presses: @unchecked Sendable { var names: [String] = [] }

/// Draws `»` before the label and triggers on a tap; a destructive button shows `!`.
private struct Arrowed: PrimitiveButtonStyle {
    func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> some View {
        HStack {
            Text(configuration.role == .destructive ? "!" : "»")
            configuration.label
        }
        .onTapGesture { configuration.trigger() }
    }
}

/// Never triggers: a style decides whether the action runs.
private struct Inert: PrimitiveButtonStyle {
    func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> some View {
        configuration.label
    }
}

@MainActor @Suite(.serialized) struct PrimitiveButtonStyleTests {
    @Test func aPrimitiveStyleDrawsTheButtonAndRunsItsActionWhenItTriggers() throws {
        let presses = Presses()
        let screen = Screen(VStack {
            Button("Guardar") { presses.names.append("Guardar") }
            Button("Borrar", role: .destructive) { presses.names.append("Borrar") }
        }.buttonStyle(Arrowed()))
        #expect(screen.strings == ["»", "Guardar", "!", "Borrar"])
        try screen.click("Guardar")
        try screen.click("Borrar")
        #expect(presses.names == ["Guardar", "Borrar"])
    }

    @Test func theActionRunsOnlyWhenTheStyleTriggersIt() throws {
        let presses = Presses()
        let screen = Screen(Button("Nada") { presses.names.append("Nada") }.buttonStyle(Inert()))
        try screen.click("Nada")
        #expect(presses.names.isEmpty)
    }

    @Test func theStyleClosestToTheButtonWins() {
        let inner = Screen(VStack {
            Button("a") {}.buttonStyle(.plain)
        }.buttonStyle(Arrowed()))
        #expect(inner.strings == ["a"])
        let outer = Screen(VStack {
            Button("b") {}.buttonStyle(Arrowed())
        }.buttonStyle(.plain))
        #expect(outer.strings == ["»", "b"])
    }
}
#endif
