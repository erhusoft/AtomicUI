#if canImport(AppKit)
import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class Log {
    var submitted = 0
    var pressed = 0
}

private struct Login: View {
    enum Field: Hashable { case user, secret }

    @State var user = ""
    @State var secret = ""
    @FocusState var field: Field?
    let log: Log

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("User", text: $user).focused($field, equals: .user)
            TextField("Secret", text: $secret).focused($field, equals: .secret)
            Button("Next") { field = .secret }
            Button("Off") { log.pressed += 1 }.disabled(true)
            Text("in \(field == .user ? "user" : field == .secret ? "secret" : "none") \(user)/\(secret)")
        }
        .onSubmit { log.submitted += 1 }
    }
}

@MainActor
private struct Mounted {
    let window: NSWindow
    let hosting: NSHostingView<Login>

    init(_ view: Login) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 260),
                          styleMask: [.titled], backing: .buffered, defer: true)
        hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 260)
        hosting.layout()
    }

    private var list: [DisplayListItem] {
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    var status: String {
        for item in list {
            if case let .text(string, _, _, _, _, _, _, _, _)? = item.content, string.hasPrefix("in ") { return string }
        }
        return ""
    }

    func click(_ text: String) {
        for item in list {
            guard case let .text(string, _, _, _, _, _, _, _, _)? = item.content, string == text else { continue }
            let location = hosting.convert(
                NSPoint(x: item.frame.x + item.size.width / 2, y: item.frame.y + item.size.height / 2), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(
                    with: type, location: location, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                if type == .leftMouseDown { hosting.mouseDown(with: event) } else { hosting.mouseUp(with: event) }
            }
            hosting.layout()
            return
        }
    }

    func key(_ characters: String, code: UInt16, shift: Bool = false) {
        hosting.keyDown(with: NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: shift ? .shift : [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!)
        hosting.layout()
    }
}

@Suite(.serialized) @MainActor
 struct FocusAndSubmitTests {
    @MainActor
    @Test func tabReturnAndFocusStateWorkWithRealKeys() {
        let log = Log()
        let view = Mounted(Login(log: log))
        #expect(view.status == "in none /")
        view.key("\t", code: 48)
        view.key("a", code: 0)
        #expect(view.status == "in user a/")
        view.key("\t", code: 48)
        view.key("b", code: 11)
        #expect(view.status == "in secret a/b")
        view.key("\u{19}", code: 48, shift: true)
        #expect(view.status == "in user a/b")
        view.key("\r", code: 36)
        #expect(log.submitted == 1)
        view.click("Next")
        #expect(view.status == "in secret a/b")
        // The keyboard focus selects what the field holds, so the typing replaces it.
        view.key("c", code: 8)
        #expect(view.status == "in secret a/c")
        view.click("Off")
        #expect(log.pressed == 0)
    }
}
#endif
