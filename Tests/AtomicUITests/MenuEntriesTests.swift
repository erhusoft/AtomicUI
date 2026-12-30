#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class MenuLog: @unchecked Sendable {
    var ran: [String] = []
    var opened: [[_MenuEntry]] = []
}

/// A short picture of a menu: actions by title, `-` for separators, `#` for headers, parentheses for disabled items and
/// `>[…]` for submenus.
private func outline(_ entries: [_MenuEntry]) -> [String] {
    entries.map { entry in
        switch entry {
        case let .action(title, _, _, _): title
        case let .disabled(title, _, _): "(\(title))"
        case .separator: "-"
        case let .header(title): "#\(title)"
        case let .submenu(title, children, _): "\(title)>[\(outline(children).joined(separator: ","))]"
        }
    }
}

private func run(_ title: String, in entries: [_MenuEntry]) {
    for entry in entries {
        switch entry {
        case let .action(name, action, _, _) where name == title: action()
        case let .submenu(_, children, _): run(title, in: children)
        default: break
        }
    }
}

private struct FileMenu: View {
    let log: MenuLog
    var body: some View {
        VStack {
            Menu("Archivo") {
                Button("Nuevo") { log.ran.append("Nuevo") }
                Divider()
                Section("Recientes") {
                    Button("a.txt") { log.ran.append("a.txt") }
                }
                Button("Guardar") { log.ran.append("Guardar") }.disabled(true)
                Menu("Exportar") {
                    Button("PDF") { log.ran.append("PDF") }
                }
            }
            Text("fila")
                .contextMenu {
                    Button("Abrir", systemImage: "folder") { log.ran.append("Abrir") }
                    Divider()
                    Button("Borrar") { log.ran.append("Borrar") }
                }
        }
    }
}

@MainActor @Suite(.serialized) struct MenuEntriesTests {
    private func screen(_ log: MenuLog) -> Screen<FileMenu> {
        let screen = Screen(FileMenu(log: log), width: 260, height: 200)
        screen.hosting.actionMenuPresenter = { log.opened.append($0) }
        screen.settle()
        return screen
    }

    @Test func aMenuKeepsItsSeparatorsSectionsDisabledItemsAndSubmenus() throws {
        let log = MenuLog()
        let screen = screen(log)
        try screen.click("Archivo")
        #expect(log.opened.map(outline) == [["Nuevo", "-", "-", "#Recientes", "a.txt", "-", "(Guardar)", "Exportar>[PDF]"]])
        run("PDF", in: log.opened[0])
        run("a.txt", in: log.opened[0])
        #expect(log.ran == ["PDF", "a.txt"])
    }

    @Test func aContextMenuKeepsItsSeparators() throws {
        let log = MenuLog()
        let screen = screen(log)
        let text = try #require(screen.texts.last { $0.string == "fila" })
        let location = screen.hosting.convert(NSPoint(x: text.x + 2, y: text.y + 2), to: nil)
        let event = try #require(NSEvent.mouseEvent(
            with: .rightMouseDown, location: location, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        screen.hosting.rightMouseDown(with: event)
        #expect(log.opened.map(outline) == [["Abrir", "-", "Borrar"]])
    }

    @Test func aTitleListPresenterStillGetsTheActionsInOrder() throws {
        let log = MenuLog()
        let screen = Screen(FileMenu(log: log), width: 260, height: 200)
        var titles: [[String]] = []
        screen.hosting.optionMenuPresenter = { list, _, choose in titles.append(list); choose(2) }
        screen.settle()
        try screen.click("Archivo")
        #expect(titles == [["Nuevo", "a.txt", "PDF"]])
        #expect(log.ran == ["PDF"])
    }
}
#endif
