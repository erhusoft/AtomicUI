import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class Log {
    var taps: [String] = []
}

private struct Panel: View {
    @State var on = false
    let log: Log

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button("Save") { log.taps.append("first") }
            Button("Save") { log.taps.append("second") }
            ForEach(["a", "b"], id: \.self) { name in
                Button(action: { log.taps.append(name) }) { Text("row \(name)") }
            }
            Toggle("Switch", isOn: $on)
        }
    }
}

/// A hosting view inside a window, clicked with real AppKit events.
@MainActor
private struct Window<Content: View> {
    let window: NSWindow
    let hosting: NSHostingView<Content>

    init(_ view: Content) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 260),
                          styleMask: [.titled], backing: .buffered, defer: true)
        hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 260)
        hosting.layout()
    }

    /// The frames of the texts that read `string`, top first, in the coordinates of the view.
    func frames(of string: String) -> [NSRect] {
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items.compactMap {
            guard case let .text(drawn, _, _, _, _, _, _, _, _)? = $0.content, drawn == string else { return nil }
            return NSRect(x: $0.frame.x, y: $0.frame.y, width: $0.size.width, height: $0.size.height)
        }.sorted { $0.minY < $1.minY }
    }

    func click(_ frame: NSRect) {
        let location = hosting.convert(NSPoint(x: frame.midX, y: frame.midY), to: nil)
        for (type, time) in [(NSEvent.EventType.leftMouseDown, 0.0), (.leftMouseUp, 0.1)] {
            let event = NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: [], timestamp: time,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            if type == .leftMouseDown {
                hosting.mouseDown(with: event)
            } else {
                hosting.mouseUp(with: event)
            }
        }
    }
}

@Suite(.serialized) struct ClickTests {
    @MainActor
    @Test func eachButtonRunsItsOwnAction() throws {
        let log = Log()
        let window = Window(Panel(log: log))
        let saves = window.frames(of: "Save")
        try #require(saves.count == 2)
        window.click(saves[1])
        window.click(saves[0])
        window.click(try #require(window.frames(of: "row b").first))
        #expect(log.taps == ["second", "first", "b"])
    }

    @MainActor
    @Test func aClickOnAToggleFlipsItAndElsewhereDoesNothing() throws {
        let log = Log()
        let window = Window(Panel(log: log))
        window.click(NSRect(x: 298, y: 2, width: 0, height: 0))
        #expect(window.frames(of: "[OFF]").count == 1)
        window.click(try #require(window.frames(of: "Switch").first))
        #expect(window.frames(of: "[ON]").count == 1)
        #expect(log.taps.isEmpty)
    }
}
