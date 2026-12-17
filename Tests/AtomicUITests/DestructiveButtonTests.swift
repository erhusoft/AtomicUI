#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct AskingTheRole: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        VStack {
            Text(configuration.role == .destructive ? "destroys" : "harmless")
            configuration.label
        }
    }
}

private struct Roles: View {
    var body: some View {
        VStack(spacing: 10) {
            Button("keep") {}
            Button("delete", role: .destructive) {}
            Button("delete quietly", role: .destructive) {}
                .buttonStyle(.borderless)
            Button("delete loudly", role: .destructive) {}
                .buttonStyle(.borderedProminent)
            Button("asked", role: .destructive) {}
                .buttonStyle(AskingTheRole())
        }
    }
}

private struct Question: View {
    @State private var asking = true

    var body: some View {
        Color.clear
            .alert("Sure?", isPresented: $asking) {
                Button("Delete", role: .destructive) {}
                Button("Stay", role: .cancel) {}
            }
    }
}

@MainActor @Suite(.serialized) struct DestructiveButtonTests {
    private func color<V: View>(of string: String, in screen: Screen<V>) throws -> (red: Double, green: Double, blue: Double) {
        for item in screen.hosting.presentedItems {
            if case .text(string, _, _, _, _, let red, let green, let blue, _)? = item.content { return (red, green, blue) }
        }
        return try #require(nil as (Double, Double, Double)?, "\(string) is not drawn")
    }

    private func isRed<V: View>(_ string: String, in screen: Screen<V>) throws -> Bool {
        let color = try color(of: string, in: screen)
        return color.red > 0.7 && color.green < 0.5 && color.blue < 0.5
    }

    @Test func aButtonThatDestroysSaysSoInRed() throws {
        let screen = Screen(Roles(), width: 240, height: 300)
        #expect(try isRed("delete", in: screen))
        #expect(try isRed("delete quietly", in: screen))
        #expect(try !isRed("keep", in: screen))
    }

    @Test func aProminentOneIsFilledWithRed() throws {
        let screen = Screen(Roles(), width: 240, height: 300)
        let text = try color(of: "delete loudly", in: screen)
        #expect(text == (1, 1, 1))
        let fills = screen.hosting.presentedItems.compactMap { item -> Double? in
            if case .path(_, let red, let green, _, _, _, _, _)? = item.content, green < 0.3 { return red }
            if case .roundedRect(_, let red, let green, _, _)? = item.content, green < 0.3 { return red }
            return nil
        }
        #expect(fills.contains { $0 > 0.7 })
    }

    @Test func aStyleOfItsOwnIsToldTheRole() {
        let screen = Screen(Roles(), width: 240, height: 300)
        #expect(screen.strings.contains("destroys"))
    }

    @Test func theRedIsBrighterInTheDark() throws {
        let screen = Screen(Roles(), width: 240, height: 300)
        let light = try color(of: "delete", in: screen)
        screen.hosting.appearance = NSAppearance(named: .darkAqua)
        screen.hosting.viewDidChangeEffectiveAppearance()
        screen.settle()
        let dark = try color(of: "delete", in: screen)
        #expect(dark.red + dark.green + dark.blue > light.red + light.green + light.blue)
    }

    @Test func theChoiceOfAnAlertThatDestroysIsRed() throws {
        let screen = Screen(Question(), width: 300, height: 300)
        #expect(try isRed("Delete", in: screen))
        #expect(try color(of: "Stay", in: screen).blue > 0.9)
    }
}
#endif
