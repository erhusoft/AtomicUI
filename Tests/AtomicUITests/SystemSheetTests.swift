#if os(macOS)
import AppKit
import AtomicCore
import Testing
@testable import AtomicUI

@MainActor private final class SheetModel: ObservableObject {
    @Published var isPaying = false
    @Published var isAsking = false
    @Published var width = 300.0
    var events: [String] = []
}

private struct Asking: View {
    @ObservedObject var model: SheetModel
    @Environment(\.controlSize) private var controlSize

    var body: some View {
        Text("pay \(controlSize == .large ? "large" : "")").frame(width: model.width, height: 200)
            .sheet(isPresented: $model.isAsking, onDismiss: { model.events.append("asked") }) {
                Text("sure").frame(width: 200, height: 100)
            }
    }
}

private struct Paying: View {
    @ObservedObject var model: SheetModel

    var body: some View {
        Color.gray.frame(width: 600, height: 400)
            .sheet(isPresented: $model.isPaying, onDismiss: { model.events.append("paid") }) { Asking(model: model) }
            .controlSize(.large)
    }
}

/// A sheet is a window over the one of its view, as in SwiftUI. The tests are of the suite of the popovers because the
/// system closes a popover when another window takes the keyboard: they cannot run at the same time.
extension SystemPopoverTests {
    fileprivate func settle(until condition: () -> Bool) async throws {
        for _ in 0..<100 where !condition() { try await Task.sleep(for: .milliseconds(30)) }
    }

    fileprivate func window(_ model: SheetModel) -> AppKit.NSWindow {
        let window = AppKit.NSWindow(contentRect: NSRect(x: 100, y: 100, width: 600, height: 400), styleMask: [.titled],
                                     backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Paying(model: model))
        window.orderFrontRegardless()
        return window
    }

    @Test func aSheetHasAWindowThatFollowsItsContent() async throws {
        let model = SheetModel()
        let window = window(model)
        defer { window.close() }
        model.isPaying = true
        try await settle { window.attachedSheet != nil }
        let sheet = try #require(window.attachedSheet)
        #expect(sheet.frame.size == NSSize(width: 300, height: 200))
        model.width = 420
        try await settle { sheet.frame.width == 420 }
        #expect(sheet.frame.size == NSSize(width: 420, height: 200))
        model.isPaying = false
        try await settle { !model.events.isEmpty }
        #expect(window.attachedSheet == nil && model.events == ["paid"])
    }

    @Test func theAppCannotQuitUnderASheetUnlessItSaysSo() async throws {
        struct Quitting: View {
            @ObservedObject var model: SheetModel
            let prevents: Bool?
            var body: some View {
                Color.white.sheet(isPresented: $model.isPaying) {
                    Color.red.frame(width: 100, height: 50).presentationPreventsAppTermination(prevents)
                }
            }
        }
        for (prevents, expected) in [(nil, true), (true, true), (false, false)] as [(Bool?, Bool)] {
            let model = SheetModel(), window = window(model)
            defer { window.close() }
            window.contentView = NSHostingView(rootView: Quitting(model: model, prevents: prevents))
            model.isPaying = true
            try await settle { window.attachedSheet?.preventsApplicationTerminationWhenModal == expected }
            #expect(window.attachedSheet?.preventsApplicationTerminationWhenModal == expected)
        }
    }

    @Test func theSheetsOverASheetGoWithIt() async throws {
        let model = SheetModel()
        let window = window(model)
        defer { window.close() }
        model.isPaying = true
        try await settle { window.attachedSheet != nil }
        let sheet = try #require(window.attachedSheet)
        model.isAsking = true
        try await settle { sheet.attachedSheet != nil }
        #expect(sheet.attachedSheet?.frame.size == NSSize(width: 200, height: 100))
        model.isPaying = false
        try await settle { model.events.contains("paid") }
        #expect(window.attachedSheet == nil && sheet.attachedSheet == nil)
    }
}
#endif
