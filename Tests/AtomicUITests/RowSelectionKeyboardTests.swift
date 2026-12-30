#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@MainActor @Suite(.serialized) struct RowSelectionKeyboardTests {
    private struct Row: Identifiable {
        let id: Int
        var title: String { "Row \(id)" }
    }

    private final class Selection {
        var ids: Set<Int> = []
        var binding: Binding<Set<Int>> { Binding(get: { self.ids }, set: { self.ids = $0 }) }
    }

    private func click<V: View>(_ id: Int, in screen: Screen<V>, flags: NSEvent.ModifierFlags = []) throws {
        let label = try #require(screen.texts.first { $0.string == "Row \(id)" })
        let location = screen.hosting.convert(NSPoint(x: label.x + 2, y: label.y + 2), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: flags, timestamp: 1, windowNumber: 0,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
            if type == .leftMouseDown { screen.hosting.mouseDown(with: event) }
            else { screen.hosting.mouseUp(with: event) }
        }
        screen.settle()
    }

    private func arrow<V: View>(_ key: KeyEquivalent, in screen: Screen<V>) throws {
        let value = String(key.character)
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 2, windowNumber: 0,
            context: nil, characters: value, charactersIgnoringModifiers: value,
            isARepeat: false, keyCode: key == .downArrow ? 125 : 126))
        screen.hosting.keyDown(with: event)
        screen.settle()
    }

    private func exercise<V: View>(_ screen: Screen<V>, selection: Selection) throws {
        try click(2, in: screen)
        #expect(selection.ids == [2])
        try click(4, in: screen, flags: .command)
        #expect(selection.ids == [2, 4])
        try click(2, in: screen, flags: .command)
        #expect(selection.ids == [4])
        try click(4, in: screen, flags: .shift)
        #expect(selection.ids == [2, 3, 4])
        try click(3, in: screen, flags: .shift)
        #expect(selection.ids == [2, 3])
        try arrow(.downArrow, in: screen)
        #expect(selection.ids == [4])
        try arrow(.upArrow, in: screen)
        #expect(selection.ids == [3])
    }

    @Test func listKeyboardAndRangeSelection() throws {
        let selection = Selection()
        let data = (1...5).map(Row.init)
        try exercise(Screen(List(data, selection: selection.binding) { Text($0.title) }), selection: selection)
    }

    @Test func tableKeyboardAndRangeSelection() throws {
        let selection = Selection()
        let data = (1...5).map(Row.init)
        try exercise(Screen(Table(data, selection: selection.binding) { TableColumn("Name", value: \.title) }),
                     selection: selection)
    }
}
#endif
