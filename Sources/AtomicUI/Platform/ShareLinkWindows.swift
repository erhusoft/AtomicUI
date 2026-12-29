import Foundation
@_spi(Host) import AtomicCore

/// What a share button hands over on Windows: what is shared as text, and the address to open, with accompanying texts.
struct _SharedText: Equatable {
    var items: [String] = []
    var open: String?
    var subject: String?
    var message: String?

    /// Joins multiple shared items into a single clipboard payload so copying all items does not overwrite earlier ones.
    var clipboardString: String? {
        guard !items.isEmpty else { return nil }
        return items.joined(separator: "\n")
    }
}

enum _WindowsShareFormat {
    /// Extracts shareable text and an optional URL to open from `item`.
    static func shared(of item: some Any, subject: String?, message: String?) -> _SharedText {
        var items: [String] = []
        var open: String?
        if let string = item as? String {
            items = [string]
        } else if let attributed = item as? AttributedString {
            items = [String(attributed.characters)]
        } else if let data = item as? Data, let string = String(data: data, encoding: .utf8) {
            items = [string]
        } else if let url = item as? URL {
            items = [url.absoluteString]
            open = url.absoluteString
        } else if let strings = item as? [String] {
            items = strings
        } else if let urls = item as? [URL] {
            items = urls.map(\.absoluteString)
            open = urls.first?.absoluteString
        } else if !(item is Image), let convertible = item as? CustomStringConvertible {
            let text = convertible.description
            if !text.isEmpty { items = [text] }
        }
        return _SharedText(items: items, open: open, subject: subject, message: message)
    }
}

#if os(Windows)
import AtomicKit

@_silgen_name("GetCursorPos")
private func _GetCursorPos(_ point: UnsafeMutablePointer<_SharePoint>?) -> Int32

/// A point of the screen, as the API of Windows keeps it.
struct _SharePoint {
    var x: Int32 = 0
    var y: Int32 = 0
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
        if let clipboardText = content.clipboardString {
            let copy = WindowsMenuItem(title: "Copy") {
                Update.begin()
                NSPasteboard.general.clearContents()
                _ = NSPasteboard.general.setString(clipboardText, forType: .string)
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

    static func shared(of item: some Any, subject: String?, message: String?) -> _SharedText {
        _WindowsShareFormat.shared(of: item, subject: subject, message: message)
    }
}
#endif
