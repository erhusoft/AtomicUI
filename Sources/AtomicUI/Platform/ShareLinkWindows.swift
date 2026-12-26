#if os(Windows)
import Foundation
import AtomicKit
@_spi(Host) import AtomicCore

@_silgen_name("GetCursorPos")
private func _GetCursorPos(_ point: UnsafeMutablePointer<_SharePoint>?) -> Int32

/// A point of the screen, as the API of Windows keeps it.
struct _SharePoint {
    var x: Int32 = 0
    var y: Int32 = 0
}

/// What a share button hands over: what is shared as text, and the address to open, with the texts that go with it.
struct _SharedText {
    var items: [String] = []
    var open: String?
    var subject: String?
    var message: String?
}

/// Opens the menu of sharing of Windows (`_Sharing` on the Mac): to copy what is shared to the clipboard, and to open
/// it, which takes the share to the app that reads it.
@MainActor enum _Sharing {
    static func present(_ content: _SharedText) {
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first else { return }
        var items: [WindowsMenuItem] = []
        if let subject = content.subject, !subject.isEmpty {
            var header = WindowsMenuItem(title: subject)
            header.kind = .header
            items.append(header)
        }
        if !content.items.isEmpty {
            let copy = WindowsMenuItem(title: "Copy") {
                Update.begin()
                NSPasteboard.general.clearContents()
                for item in content.items { NSPasteboard.general.setString(item, forType: .string) }
                Update.end()
            }
            items.append(copy)
        }
        if let open = content.open, let url = URL(string: open) {
            let opener = WindowsMenuItem(title: "Open") {
                Update.begin()
                _ = NSWorkspace.shared.open(url)
                Update.end()
            }
            items.append(opener)
        }
        if let message = content.message, !message.isEmpty {
            items.append(.separator)
            var note = WindowsMenuItem(title: message)
            note.kind = .header
            items.append(note)
        }
        guard !items.isEmpty else { return }
        var where_ = _SharePoint()
        _GetCursorPos(&where_)
        let at = NSPoint(x: Double(where_.x) - window.screenFrame.origin.x,
                         y: Double(where_.y) - window.screenFrame.origin.y)
        WindowsMenu.popUp(items, at: at, in: window)
    }
}

extension _Sharing {
    /// What an item that is shared says as text: strings and data go as they are, an address opens, and an image
    /// cannot be shared yet, for the clipboard of Windows only takes texts here.
    static func shared(of item: some Any, subject: String?, message: String?) -> _SharedText {
        var text: String?
        var open: String?
        if let string = item as? String {
            text = string
        } else if let data = item as? Data, let string = String(data: data, encoding: .utf8) {
            text = string
        } else if let url = item as? URL {
            text = url.absoluteString
            open = url.absoluteString
        }
        return _SharedText(items: text.map { [$0] } ?? [], open: open,
                           subject: subject, message: message)
    }
}

#endif
