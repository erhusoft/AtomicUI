#if canImport(AppKit)
import Testing
import AppKit
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

/// The fill colors drawn, as (red, green, blue).
@MainActor private func fills(_ view: some View) -> [[Double]] {
    let screen = Screen(view)
    guard let output = screen.hosting.currentDisplayListOutput,
          let list = screen.hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items.withPicturesOpened.compactMap { item -> [Double]? in
        switch item.content {
        case let .capsule(r, g, b, _)?, let .roundedRect(_, r, g, b, _)?, let .fillRect(r, g, b, _)?, let .ellipse(r, g, b, _)?:
            return [r, g, b]
        case let .text(_, _, _, _, _, r, g, b, _)?, let .path(_, r, g, b, _, _, _, _)?:
            return [r, g, b]
        case let .control(control)? where control.isOn || control.isProminent:
            // A native control in the accent shows the tint, or else the system blue.
            guard let tint = control.tint else { return systemBlue }
            return [tint.red, tint.green, tint.blue]
        default:
            return nil
        }
    }
}

private let red = [1.0, 0.231, 0.188]
private let systemBlue = [0.0, 0.478, 1.0]

private func has(_ colors: [[Double]], _ color: [Double]) -> Bool {
    colors.contains { zip($0, color).allSatisfy { abs($0 - $1) < 0.01 } }
}

@MainActor @Suite(.serialized) struct TintTests {
    @Test func aSwitchIsFilledWithTheTintWhenOn() {
        let tinted = fills(Toggle("x", isOn: .constant(true)).toggleStyle(.switch).tint(.red))
        #expect(has(tinted, red))
        #expect(!has(tinted, systemBlue))
        #expect(has(fills(Toggle("x", isOn: .constant(true)).toggleStyle(.switch)), systemBlue))
    }

    @Test func aCheckboxKeepsTheAccentAndAProgressUsesTintOnlyWhenKey() {
        // A checkbox keeps the system accent whatever the tint, as SwiftUI on the Mac; a determinate
        // progress bar is gray in an inactive window and takes the tint in the key window.
        let checkbox = fills(Toggle("x", isOn: .constant(true)).toggleStyle(.checkbox).tint(.red))
        #expect(has(checkbox, systemBlue) && !has(checkbox, red))
        let gray = [0.7255, 0.7255, 0.7255]
        let inactive = fills(ProgressView(value: 0.5).progressViewStyle(.linear).frame(width: 100).tint(.red)
            .environment(\.controlActiveState, .inactive))
        #expect(has(inactive, gray) && !has(inactive, red))
        let active = fills(ProgressView(value: 0.5).progressViewStyle(.linear).frame(width: 100).tint(.red)
            .environment(\.controlActiveState, .key))
        #expect(has(active, red))
    }

    @Test func theInnermostTintWinsAndNilGoesBackToTheDefault() {
        let inner = fills(VStack { Toggle("x", isOn: .constant(true)).toggleStyle(.switch).tint(.red) }.tint(.green))
        #expect(has(inner, red))
        let reset = fills(VStack { Toggle("x", isOn: .constant(true)).toggleStyle(.switch).tint(nil) }.tint(.red))
        #expect(has(reset, systemBlue))
    }
}
#endif
