#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct CustomGaugeStyle: GaugeStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            Text("custom:\(Int((configuration.value * 100).rounded()))")
            configuration.label ?? AnyView(EmptyView())
        }
    }
}

@MainActor @Suite(.serialized) struct DividerGaugeMenuParityTests {
    private func items(_ view: some View, width: Double = 220, height: Double = 80) -> [DisplayListItem] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items.withPicturesOpened
    }

    @Test func dividerIsHorizontalInVStackAndVerticalInHStack() throws {
        let horizontal = items(VStack { Text("A"); Divider(); Text("B") }.frame(width: 120))
        let hLine = try #require(horizontal.first {
            if case .fillRect? = $0.content { return true } else { return false }
        })
        #expect(hLine.size.width == 120 && hLine.size.height == 1)

        let vertical = items(HStack { Text("A"); Divider().frame(height: 24); Text("B") })
        let vLine = try #require(vertical.first {
            if case .fillRect? = $0.content { return true } else { return false }
        })
        #expect(vLine.size.width == 1 && vLine.size.height == 24)
    }

    @Test func menuUsesNativePullDownBezelByDefaultAndOmitsItWhenBorderless() {
        let bordered = items(Menu("Opciones") { Button("Uno") {} })
        #expect(bordered.contains {
            if case let .control(control)? = $0.content { return control.kind == .pullDownButton }
            return false
        })

        let borderless = items(Menu("Opciones") { Button("Uno") {} }.menuStyle(.borderlessButton))
        #expect(!borderless.contains { if case .control? = $0.content { true } else { false } })
        #expect(borderless.contains {
            // The arrow is drawn with two strokes.
            if case .path? = $0.content { return $0.size.width < 9 && $0.size.height < 6 }
            return false
        })
    }

    @Test func gaugeDrawsCapacityBarAndHonorsCustomStyleAndTint() throws {
        let custom = Screen(
            Gauge(value: 60, in: 0...100) { Text("Nivel") }
                .gaugeStyle(CustomGaugeStyle())
        )
        #expect(custom.strings.contains("custom:60"))
        #expect(custom.strings.contains("Nivel"))

        let standard = items(Gauge(value: 0.6) { Text("Nivel") }.frame(width: 180))
        let filledGreen = standard.contains {
            if case let .path(_, red, green, blue, _, _, _, _)? = $0.content {
                return green > red + 0.3 && green > blue + 0.3
            }
            return false
        }
        #expect(filledGreen, "default macOS linear capacity gauge should fill in system green")

        let tinted = items(Gauge(value: 0.6) { Text("Nivel") }.tint(.red).frame(width: 180))
        let filledRed = tinted.contains {
            if case let .path(_, red, green, blue, _, _, _, _)? = $0.content {
                return red > green + 0.3 && red > blue + 0.3
            }
            return false
        }
        #expect(filledRed, "tinted linear capacity gauge should fill in the tint color")
    }
}
#endif
