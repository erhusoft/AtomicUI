#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// What one hosting view shows can read, change and follow the state of another one.
@MainActor @Suite(.serialized) struct StateAcrossHostingViewsTests {
    private final class Kept: @unchecked Sendable { var binding: Binding<Int>? }

    private struct Owner: View {
        let kept: Kept
        @State private var count = 1

        var body: some View {
            let _ = kept.binding = $count
            Text("owner \(count)")._onPress { count += 1 }
        }
    }

    private struct Reader: View {
        @Binding var count: Int
        var body: some View { Text("reader \(count)")._onPress { count += 10 } }
    }

    @Test func aBindingWorksInAnotherView() async throws {
        let kept = Kept()
        let owner = Stage(Owner(kept: kept))
        let reader = Stage(Reader(count: try #require(kept.binding)))
        #expect(reader.strings == ["reader 1"])
        try owner.click("owner 1")
        #expect(owner.strings == ["owner 2"])
        try await reader.wait { reader.strings == ["reader 2"] }
        #expect(reader.strings == ["reader 2"])
        try reader.click("reader 2")
        try await owner.wait { owner.strings == ["owner 12"] && reader.strings == ["reader 12"] }
        #expect(owner.strings == ["owner 12"] && reader.strings == ["reader 12"])
    }

    @Test func theStateOfAViewThatWentIsStillRead() throws {
        let kept = Kept()
        var owner: Stage? = Stage(Owner(kept: kept))
        let binding = try #require(kept.binding)
        owner?.close()
        owner = nil
        let reader = Stage(Reader(count: binding))
        #expect(reader.strings == ["reader 1"])
    }

    @Test func aRuleReadsAnAttributeOfAnotherStorage() throws {
        let other = GraphHost(), kept = Kept()
        other.makeRootView(Owner(kept: kept)) { Owner._makeView(view: $0, inputs: $1) }
        other.render(at: Time(seconds: 0)) { _ in }
        #expect(Stage(Reader(count: try #require(kept.binding))).strings == ["reader 1"])
    }

    private struct TestApp: App {
        nonisolated(unsafe) static var binding: Binding<Int>?
        @State private var count = 5
        init() {}
        var body: some Scene {
            let _ = Self.binding = $count
            Window("W", id: "w") { Reader(count: $count) }
        }
    }

    @Test func aWindowFollowsTheStateOfItsApp() async throws {
        let registry = _SceneRegistry()
        let runner = _AppRunner(TestApp())
        runner.launch(in: registry)
        defer { registry.dismissWindow(id: "w", value: nil) }
        let window = try #require(registry.nativeWindow(0))
        func strings() -> [String] {
            window.contentView?.layoutSubtreeIfNeeded()
            return (window.contentView as? any _PresentingView)?.presentedItems.compactMap {
                if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { string } else { nil }
            } ?? []
        }
        #expect(strings() == ["reader 5"])
        try #require(TestApp.binding).wrappedValue = 6
        for _ in 0..<100 where strings() != ["reader 6"] { try await Task.sleep(for: .milliseconds(20)) }
        #expect(strings() == ["reader 6"])
    }

    private struct Popping: View {
        @State var isShown = false
        @State var count = 1

        var body: some View {
            VStack {
                Text("show")._onPress { isShown = true }
                Text("add")._onPress { count += 1 }
            }
            .popover(isPresented: $isShown) { Text("plain \(count)").padding() }
        }
    }

    @Test func whatAPopoverShowsFollowsTheViewItComesFrom() async throws {
        let stage = Stage(Popping(), isShown: true)
        defer { stage.close() }
        try stage.click("show")
        func shown() -> [String] {
            AppKit.NSApplication.shared.windows.lazy.compactMap { $0.contentViewController?.view as? AtomicUI.NSHostingView<AnyView> }
                .map { view in view.layout(); return Stage.strings(of: view) }.first { $0.first?.hasPrefix("plain") == true } ?? []
        }
        try await stage.wait { shown() == ["plain 1"] }
        #expect(shown() == ["plain 1"])
        try stage.click("add")
        try await stage.wait { shown() == ["plain 2"] }
        #expect(shown() == ["plain 2"])
    }
}

@MainActor private protocol _PresentingView { var presentedItems: [DisplayListItem] { get } }
extension AtomicUI.NSHostingView: _PresentingView {}
#endif
