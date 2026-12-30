#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct Probe: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.controlActiveState) private var state

    var body: some View {
        Text("\(scheme == .dark ? "dark" : "light") \(state == .key ? "key" : state == .active ? "active" : "inactive")")
    }
}

private struct Page: View {
    let scheme: ColorScheme?
    var body: some View {
        VStack {
            Probe()
            Text("pide").preferredColorScheme(scheme)
        }
    }
}

@MainActor
private func texts(_ hosting: NSHostingView<some View>) -> [String] {
    guard let output = hosting.currentDisplayListOutput,
          let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items.compactMap {
        if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { return string }
        return nil
    }
}

@MainActor @Suite(.serialized) struct WindowSchemeAndActiveStateTests {
    private func window<V: View>(_ view: V, appearance: NSAppearance? = nil) -> (NSWindow, NSHostingView<V>) {
        let hosting = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
                              styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.appearance = appearance
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
        return (window, hosting)
    }

    @Test func aViewThatAsksForASchemeChangesTheWholeWindow() throws {
        let (window, hosting) = window(Page(scheme: .dark), appearance: NSAppearance(named: .aqua))
        defer { window.close() }
        #expect(window.appearance?.name == .darkAqua)
        #expect(try #require(texts(hosting).first).hasPrefix("dark"))

        hosting.rootView = Page(scheme: .light)
        hosting.layout()
        #expect(window.appearance?.name == .aqua)
        #expect(try #require(texts(hosting).first).hasPrefix("light"))

        hosting.rootView = Page(scheme: nil)
        hosting.layout()
        #expect(window.appearance == nil)
    }

    @Test func anAppearanceTheAppSetIsLeftAloneWhenNoViewAsks() {
        let (window, _) = window(Page(scheme: nil), appearance: NSAppearance(named: .darkAqua))
        defer { window.close() }
        #expect(window.appearance?.name == .darkAqua)
    }

    @Test func aWindowThatStopsBeingTheKeyOneIsDrawnAgain() {
        let (window, hosting) = window(Toggle("Wi-Fi", isOn: .constant(true)))
        defer { window.close() }
        // As if it had been the key window until now.
        hosting.graphHost?.data.environment.value.controlActiveState = .key
        hosting.layout()
        hosting.needsDisplay = false
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        #expect(hosting.graphHost?.data.environment.value.controlActiveState != .key)
        #expect(hosting.needsDisplay)
    }

    @Test func theViewsKnowWhetherTheirWindowIsTheKeyOne() throws {
        #expect(NSHostingView<Probe>.controlActiveState(isKeyWindow: true, isAppActive: false) == .key)
        #expect(NSHostingView<Probe>.controlActiveState(isKeyWindow: false, isAppActive: true) == .active)
        #expect(NSHostingView<Probe>.controlActiveState(isKeyWindow: false, isAppActive: false) == .inactive)
        let (window, hosting) = window(Probe())
        defer { window.close() }
        let expected = NSHostingView<Probe>.controlActiveState(isKeyWindow: window.isKeyWindow,
                                                                isAppActive: NSApp?.isActive ?? false)
        let word = expected == .key ? "key" : expected == .active ? "active" : "inactive"
        #expect(try #require(texts(hosting).first).hasSuffix(word))
    }
}
#endif
