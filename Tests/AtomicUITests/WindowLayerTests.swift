#if os(macOS)
import AppKit
import AtomicGraph
import AtomicRender
import Testing
@_spi(Host) @testable import AtomicCore
@testable import AtomicUI

/// Where the content of a window is drawn.
@MainActor @Suite struct WindowLayerTests {
    /// The layers inside the one of `view` that belong to no view.
    private func drawn(_ view: NSView) -> [CALayer] { (view.layer?.sublayers ?? []).filter { $0.delegate == nil && $0.zPosition < 0 } }

    @Test func theContentOfAWindowHasALayerOfItsOwn() throws {
        let stage = Stage(Color.red, width: 60, height: 40, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        let layer = try #require(drawn(stage.hosting).first)
        #expect(layer.contents != nil)
        // Also under the title bar.
        #expect(layer.frame.size == stage.window.frame.size)
        // Drawn again in the same one.
        stage.hosting.display()
        #expect(drawn(stage.hosting).count == 1)
    }

    @Test func aViewThatIsNoLongerTheContentDrawsInItsOwn() throws {
        let stage = Stage(Color.red, width: 60, height: 40, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        try #require(drawn(stage.hosting).count == 1)
        let around = NSView(frame: stage.hosting.frame)
        around.wantsLayer = true
        stage.window.contentView = around
        around.addSubview(stage.hosting)
        stage.settle()
        stage.hosting.display()
        #expect(drawn(stage.hosting).isEmpty)
    }

    @Test func aPictureOfTheViewIsDrawnWhereItWasAsked() throws {
        let stage = Stage(Color(red: 1, green: 0, blue: 0).opacity(0.5), width: 60, height: 40, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        let picture = try #require(stage.hosting.bitmapImageRepForCachingDisplay(in: stage.hosting.bounds))
        // Once, and not again with the layer.
        stage.hosting.cacheDisplay(in: stage.hosting.bounds, to: picture)
        let color = try #require(picture.colorAt(x: picture.pixelsWide / 2, y: picture.pixelsHigh / 2))
        #expect(abs(color.alphaComponent - 0.5) < 0.02 && color.redComponent > 0.8 && color.greenComponent < 0.3)
    }
}

/// A control is one thing for what is around it, with its bezel and its title.
@MainActor @Suite struct FadedControlTests {
    private func layers(_ view: some View) throws -> (opacities: [Double], controls: Int) {
        let host = GraphHost(sharedGraph: Graph())
        var outputs: ViewOutputs?
        host.onInstantiateOutputs = { h in
            let view = view.opacity(0.5).frame(width: 200, height: 60)
            outputs = h.makeRootView(view) { value, inputs in type(of: view)._makeView(view: value, inputs: inputs) }
        }
        host.instantiateIfNeeded()
        host.render(at: Time(seconds: 0)) { _ in }
        let items = withExtendedLifetime(host) { outputs?[DisplayListOutputKey.self]?.value.items ?? [] }
        let commands = try DisplayList(items: items).renderDisplayList().commands
        var opacities: [Double] = [], controls = 0
        for command in commands {
            if case let .beginLayer(opacity, _, _) = command { opacities.append(opacity) }
            if case .control = command { controls += 1 }
        }
        return (opacities, controls)
    }

    @Test func aFadedControlIsFadedAsAWhole() throws {
        let button = try layers(Button("OK") {}.buttonStyle(.bordered))
        #expect(button.opacities == [0.5] && button.controls == 1)
        let field = try layers(TextField("", text: .constant("abc")))
        #expect(field.opacities == [0.5] && field.controls == 1)
        let choice = try layers(Picker("", selection: .constant(1)) { Text("a").tag(1); Text("b").tag(2) }.pickerStyle(.segmented).labelsHidden())
        #expect(choice.opacities == [0.5] && choice.controls == 1)
        let popup = try layers(Picker("", selection: .constant(1)) { Text("a").tag(1); Text("b").tag(2) }.labelsHidden())
        #expect(popup.opacities == [0.5] && popup.controls == 1)
    }
}
#endif
