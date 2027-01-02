#if os(Windows)
import Testing
import WinSDK
import AtomicGraphics
import AtomicKit
@testable import AtomicUI

/// Whether the process has a desktop of its own: in a session of services its window station is a service one.
private enum HostDesktop {
    static var isPresent: Bool {
        var name = [WCHAR](repeating: 0, count: 128)
        var needed: DWORD = 0
        guard GetUserObjectInformationW(GetProcessWindowStation(), Int32(2) /* UOI_NAME */, &name,
                                        DWORD(MemoryLayout<WCHAR>.size * name.count), &needed) else { return false }
        let station = String(decoding: name.prefix(while: { $0 != 0 }), as: UTF16.self)
        return !station.hasPrefix("Service-")
    }
}

/// A view that fills its bounds with a color through `drawingContext`.
@MainActor private final class HostFill: NSView {
    let color: CGColor

    init(_ color: CGColor, _ frame: NSRect) {
        self.color = color
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = drawingContext else { return }
        context.setFillColor(color)
        context.fill(bounds)
    }
}

/// A view that hosts views draws where the view that holds it puts it, not twice as far: one that paints in the
/// window by itself paints at its frame when nothing holds it, and at the origin when one does, for the one that
/// holds it has moved the target to its frame already.
@MainActor @Suite(.serialized, .enabled(if: HostDesktop.isPresent)) struct HostingSubviewWindowsTests {
    private let background = CGColor(red: 0, green: 0, blue: 1, alpha: 1)
    private let red = CGColor(red: 1, green: 0, blue: 0, alpha: 1)

    /// What the window shows, in the coordinates of its client, as red, green and blue from 0 to 255.
    private func pixelsOf(_ window: NSWindow) throws -> (Int, Int) -> [Int] {
        // The number of a window of AppKit is its HWND on Windows.
        let hwnd = try #require(HWND(bitPattern: window.windowNumber))
        var client = POINT(x: 0, y: 0)
        var frame = RECT()
        _ = ClientToScreen(hwnd, &client)
        _ = GetWindowRect(hwnd, &frame)
        let width = Int(frame.right - frame.left), height = Int(frame.bottom - frame.top)
        let scale = Double(GetDpiForWindow(hwnd)) / 96.0

        var info = BITMAPINFO()
        info.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
        info.bmiHeader.biWidth = LONG(width)
        info.bmiHeader.biHeight = -LONG(height)
        info.bmiHeader.biPlanes = 1
        info.bmiHeader.biBitCount = 32
        info.bmiHeader.biCompression = DWORD(BI_RGB)
        let hdc = try #require(CreateCompatibleDC(nil))
        defer { _ = DeleteDC(hdc) }
        var bits: UnsafeMutableRawPointer?
        let bitmap = try #require(CreateDIBSection(hdc, &info, UINT(DIB_RGB_COLORS), &bits, nil, 0))
        defer { _ = DeleteObject(bitmap) }
        _ = SelectObject(hdc, bitmap)
        #expect(PrintWindow(hwnd, hdc, UINT(2) /* PW_RENDERFULLCONTENT */))
        _ = GdiFlush()
        try #require(width > 0 && height > 0 && bits != nil, "the window shows something")
        let pixels = Array(UnsafeBufferPointer(start: try #require(bits).assumingMemoryBound(to: UInt32.self),
                                                count: width * height))
        let left = Int(client.x) - Int(frame.left), top = Int(client.y) - Int(frame.top)

        return { x, y in
            let column = min(width - 1, max(0, Int((Double(x) + 0.5) * scale) + left))
            let row = min(height - 1, max(0, Int((Double(y) + 0.5) * scale) + top))
            let value = pixels[row * width + column]
            return [Int((value >> 16) & 0xFF), Int((value >> 8) & 0xFF), Int(value & 0xFF)]
        }
    }

    private func expect(_ read: (Int, Int) -> [Int], _ color: CGColor, at x: Int, _ y: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        let wanted = [Int((color.red * 255).rounded()), Int((color.green * 255).rounded()), Int((color.blue * 255).rounded())]
        let value = read(x, y)
        let isColor = zip(value, wanted).allSatisfy { abs($0 - $1) <= 3 }
        #expect(isColor, "at (\(x), \(y)) expected \(wanted), got \(value)", sourceLocation: sourceLocation)
    }

    @Test func aHostedViewHeldByAnotherViewIsDrawnOnceWhereItIsHeld() throws {
        let root = HostFill(background, NSRect(x: 0, y: 0, width: 120, height: 120))
        // Where the root holds it: from 30 to 50 across, from 40 to 60 down.
        let hosting = NSHostingView<AnyView>(unsized: AnyView(AtomicUI.Color(red: 1, green: 0, blue: 0).frame(width: 20, height: 20)))
        hosting.frame = NSRect(x: 30, y: 40, width: 20, height: 20)
        root.addSubview(hosting)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 120), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = root
        // The number of a window of AppKit is its HWND on Windows.
        let hwnd = try #require(HWND(bitPattern: window.windowNumber))
        _ = ShowWindow(hwnd, SW_SHOWNOACTIVATE)
        _ = RedrawWindow(hwnd, nil, nil, UINT(RDW_INVALIDATE | RDW_UPDATENOW | RDW_ALLCHILDREN))
        defer { window.close() }
        let read = try pixelsOf(window)

        expect(read, red, at: 40, 50)
        expect(read, background, at: 25, 50)
        expect(read, background, at: 55, 50)
        // Twice as far is where it would land if the view that holds it and the view itself had both moved it.
        expect(read, background, at: 70, 90)
    }
}
#endif
