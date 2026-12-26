#if os(Windows)
import Foundation
import CAtomicKitWin
import AtomicKit
@_spi(Host) import AtomicCore

// ── El árbol de accesibilidad de un hosting view, servido a UI Automation ───
extension NSHostingView {
    /// Schedules an update of the UI Automation tree when `presentedItems` actually changed.
    /// The first push runs immediately so UIA clients see the tree right away; subsequent rapid updates
    /// (e.g. 60 Hz animations or scrolling) are debounced to 100 ms, matching macOS `HostingAccessibility`.
    func pushWindowsAccessibilityTree() {
        guard let window, window.contentView === self, window.hwnd != nil else { return }
        if let last = windowsLastUiaItems, Self.sameBuffer(last, presentedItems) { return }
        if windowsLastUiaItems == nil {
            windowsLastUiaItems = presentedItems
            commitWindowsAccessibilityTree()
            return
        }
        windowsLastUiaItems = presentedItems
        guard windowsUiaPending == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.windowsUiaPending = nil
                self.commitWindowsAccessibilityTree()
            }
        }
        windowsUiaPending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }

    /// Puts the tree of UI Automation up to date: the nodes of the display list, flattened with the ids their place
    /// gives them, and the rects in the coordinates of the client of the window.
    private func commitWindowsAccessibilityTree() {
        guard let window, window.contentView === self, let hwnd = window.hwnd else { return }
        let tree = _AccessibilityTree(presentedItems)
        guard !tree.nodes.isEmpty else { return }
        var flat: [FlatAccessibilityNode] = []
        func add(_ node: _AccessibilityNode, parent: Int32) -> Int32 {
            let id = Int32(flat.count + 1)
            flat.append(FlatAccessibilityNode(node: node, parent: parent))
            for child in node.children { _ = add(child, parent: id) }
            return id
        }
        for node in tree.nodes { _ = add(node, parent: 0) }

        // El nodo 0 es la ventana; los elementos de las vistas cuelgan de él.
        // Mantener los buffers UTF-8 vivos durante toda la llamada a setTree.
        let offsetX = frame.origin.x, offsetY = frame.origin.y
        var cStrings: [UnsafeMutablePointer<CChar>] = []
        func strdupCopy(_ s: String) -> UnsafePointer<CChar> {
            let bytes = Array(s.utf8) + [0]
            let ptr = UnsafeMutablePointer<CChar>.allocate(capacity: bytes.count)
            for (i, b) in bytes.enumerated() { ptr[i] = CChar(bitPattern: b) }
            cStrings.append(ptr)
            return UnsafePointer(ptr)
        }
        defer { for ptr in cStrings { ptr.deallocate() } }

        var nodes: [AtkUiaNode] = [
            AtkUiaNode(id: 0, parent: -1, name: strdupCopy(window.title),
                       controlType: 50033 /* Pane */,
                       x: Int32(frame.origin.x), y: Int32(frame.origin.y),
                       w: Int32(frame.size.width), h: Int32(frame.size.height), isButton: 0),
        ]
        for entry in flat {
            nodes.append(AtkUiaNode(
                id: Int32(nodes.count),
                parent: entry.parent,
                name: strdupCopy(entry.node.spoken),
                controlType: windowsControlType(of: entry.node.role),
                x: Int32(entry.node.frame.origin.x + offsetX),
                y: Int32(entry.node.frame.origin.y + offsetY),
                w: Int32(entry.node.frame.width),
                h: Int32(entry.node.frame.height),
                isButton: entry.node.role == .button ? 1 : 0))
        }
        windowsAccessibilityNodes = flat.map(\.node)
        WindowsUIA.shared.setTree(hwnd: UInt(bitPattern: hwnd), nodes: nodes)
        // El handler de invocación, una vez: reparte al hosting view que puso el último árbol.
        if NSWindowInterop.uiaInvoke == nil {
            NSWindowInterop.uiaInvoke = { _, id in
                MainActor.assumeIsolated { WindowsUIAInvoke.shared.invoke(id) }
            }
        }
        if NSWindowInterop.uiaGetObject == nil {
            NSWindowInterop.uiaGetObject = { pointer, wparam, lparam in
                atkwin_uia_getobject(pointer, wparam, lparam)
            }
        }
        WindowsUIAInvoke.shared.handler = { [weak self] id in
            self?.invokeWindowsAccessibilityNode(id)
        }
    }

    /// Runs what the element of UIA with `id` does: the press of a control.
    func invokeWindowsAccessibilityNode(_ id: Int) {
        let flat = windowsAccessibilityNodes
        guard id >= 1, flat.indices.contains(id - 1) else { return }
        let node = flat[id - 1]
        guard let action = node.details.actions.first(where: { $0.kind == .press }) ?? node.details.actions.first
        else { return }
        Update.begin()
        action.handler()
        Update.end()
        needsDisplay = true
    }

    /// The ControlType of UIA that means each role of the views.
    private func windowsControlType(of role: _AccessibilityRole) -> Int32 {
        switch role {
        case .button, .disclosure, .colorWell, .date, .menuButton: return 50000
        case .checkBox, .switch, .toggle, .radioButton: return 50002
        case .radioGroup: return 50026
        case .popUpButton: return 50003
        case .link: return 50005
        case .slider: return 50015
        case .stepper: return 50016
        case .textField, .secureField, .textArea: return 50004
        case .staticText, .heading, .columnHeader: return 50020
        case .image: return 50006
        case .list, .table, .scrollArea: return 50008
        case .row, .cell: return 50007
        case .tab: return 50019
        case .tabGroup: return 50018
        case .split, .splitter: return 50032
        case .progress, .busy: return 50012
        case .group, .unknown: return 50026
        }
    }
}

/// Una fila de la lista plana que se sirvió a UIA la última vez.
struct FlatAccessibilityNode {
    var node: _AccessibilityNode
    var parent: Int32
}

/// El hosting view que sirve el árbol, para las invocaciones de UIA.
@MainActor final class WindowsUIAInvoke {
    static let shared = WindowsUIAInvoke()
    var handler: ((Int) -> Void)?
    func invoke(_ id: Int) { handler?(id) }
}
#endif
