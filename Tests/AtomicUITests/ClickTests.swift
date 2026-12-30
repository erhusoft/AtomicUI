#if canImport(AppKit)
import Testing
import AtomicRender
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

    /// Where ticked checkboxes are drawn.
    func ticked() -> [NSRect] {
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items.compactMap {
            guard case let .control(control)? = $0.content, control.kind == .checkbox, control.isOn else { return nil }
            return NSRect(x: $0.frame.x, y: $0.frame.y, width: $0.size.width, height: $0.size.height)
        }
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

@Suite(.serialized) @MainActor
 struct ClickTests {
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
        #expect(window.ticked().isEmpty)
        window.click(try #require(window.frames(of: "Switch").first))
        #expect(window.ticked().count == 1)
        #expect(log.taps.isEmpty)
    }
}

private struct Form: View {
    @State var name = ""
    @State var city = ""
    @State var level = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Name", text: $name)
            TextField("City", text: $city)
            Text("hello \(name)!")
            Slider(value: $level, in: 0...10, step: 1)
            Text("level \(Int(level))")
        }
    }
}

private extension Window {
    /// How many text cursors are showing.
    var cursors: Int {
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return 0 }
        return list.items.filter {
            guard case let .fillRect(_, _, _, alpha)? = $0.content else { return false }
            return $0.size.width == 1.5 && alpha > 0
        }.count
    }


    func key(_ characters: String, code: UInt16) {
        hosting.keyDown(with: NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
            keyCode: code)!)
        hosting.layout()
    }
}

@Suite(.serialized) @MainActor
 struct TypingTests {
    @MainActor
    @Test func keysWriteIntoTheClickedTextField() throws {
        let window = Window(Form())
        window.click(try #require(window.frames(of: "Name").first))
        window.key("h", code: 4)
        window.key("i", code: 34)
        window.key("x", code: 7)
        window.key("\u{7F}", code: 51)
        #expect(window.frames(of: "hello hi!").count == 1)
        window.hosting.insertText("é", replacementRange: NSRange(location: NSNotFound, length: 0))
        window.hosting.layout()
        #expect(window.frames(of: "hello hié!").count == 1)
    }

    @MainActor
    @Test func clickingTheEndOfTheSliderSetsItsMaximum() throws {
        let window = Window(Form())
        let label = try #require(window.frames(of: "level 0").first)
        // The track is the 20 points above the spacing over the label.
        window.click(NSRect(x: 296, y: label.minY - 20, width: 0, height: 0))
        #expect(window.frames(of: "level 10").count == 1)
    }

    /// A disabled slider lets the click through to what is behind, as in SwiftUI of macOS 15.8.3, where a disabled
    /// button does not [O: AtomicUI/Probes, `hits`].
    @MainActor
    @Test func aDisabledSliderLetsTheClickThrough() throws {
        let log = Log()
        let window = Window(ZStack {
            Color.gray.onTapGesture { log.taps.append("behind") }
            Slider(value: .constant(0.5)).disabled(true)
        })
        window.click(NSRect(x: 150, y: 130, width: 0, height: 0))
        #expect(log.taps == ["behind"])
    }

    @MainActor
    @Test func onlyTheFocusedFieldShowsItsCursor() throws {
        let window = Window(Form())
        #expect(window.cursors == 0)
        window.click(try #require(window.frames(of: "Name").first))
        #expect(window.cursors == 1)
        window.click(try #require(window.frames(of: "City").first))
        #expect(window.cursors == 1)
        window.click(NSRect(x: 298, y: 2, width: 0, height: 0))
        #expect(window.cursors == 0)
    }
}
#endif
