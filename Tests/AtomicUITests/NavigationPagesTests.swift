#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// What a page under another one hears, and what the window shows of the pages [O: mini app with SwiftUI].
@MainActor @Suite(.serialized) struct NavigationPagesTests {
    private final class Model: ObservableObject {
        @Published var isShown = false
        @Published var count = 0
        var log: [String] = []
    }

    private struct Page: View {
        let name: String
        var title = ""
        var hidesBack = false
        @ObservedObject var model: Model

        var body: some View {
            Text("\(name) \(model.count)")
                .onAppear { model.log.append("\(name) appears") }
                .onDisappear { model.log.append("\(name) goes") }
                .onChange(of: model.count) { _, new in model.log.append("\(name) sees \(new)") }
                .navigationTitle(title)
                .navigationBarBackButtonHidden(hidesBack)
        }
    }

    private struct Pages: View {
        var hidesBack = false
        @ObservedObject var model: Model

        var body: some View {
            NavigationStack {
                Page(name: "root", model: model)
                    .navigationDestination(isPresented: $model.isShown) {
                        Page(name: "page", title: "Page", hidesBack: hidesBack, model: model)
                    }
            }
            .frame(width: 400, height: 200)
        }
    }

    private func settle(_ window: AppKit.NSWindow) async throws {
        for _ in 0..<6 {
            window.contentView?.needsLayout = true
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    @Test func aCoveredPageIsStillThereAndSeesChanges() throws {
        let model = Model()
        let screen = Screen(Pages(model: model), width: 400, height: 200)
        #expect(model.log == ["root appears"])
        model.isShown = true
        screen.settle()
        #expect(screen.strings.contains("page 0") && !screen.strings.contains("root 0"))
        model.count = 1
        screen.settle()
        #expect(model.log.first == "root appears" && Set(model.log) == ["root appears", "page appears", "root sees 1", "page sees 1"])
        model.isShown = false
        screen.settle()
        #expect(screen.strings == ["root 1"])
        #expect(model.log.last == "page goes" && !model.log.contains("root goes"))
    }

    @Test(arguments: [false, true]) func theWindowHasTheButtonThatGoesBack(hidesBack: Bool) async throws {
        let model = Model()
        let entry = try #require(WindowGroup("Scene") { Pages(hidesBack: hidesBack, model: model) }._sceneEntries().first)
        let window = try #require(entry.makeWindow()?.window)
        let native = window.ensureNativeAppKitWindow()
        window.isReleasedWhenClosed = false
        defer { window.close() }
        try await settle(native)
        #expect(native.toolbar == nil && native.title == "Scene")
        model.isShown = true
        try await settle(native)
        #expect(native.title == "Page")
        if hidesBack {
            #expect(native.toolbar == nil)
            model.isShown = false
        } else {
            let item = try #require(native.toolbar?.items.first)
            #expect(native.toolbar?.items.count == 1 && item.isNavigational)
            #expect(item.view?.frame.size == NSSize(width: 29, height: 28))
            model.isShown = false
        }
        try await settle(native)
        #expect(native.toolbar == nil && native.title == "Scene")
    }
}
#endif
