import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("TabBarAndSelectionTypesTests")
@MainActor
struct TabBarAndSelectionTypesTests {

    @Test("TabBarPlacement values and hashing")
    func testTabBarPlacement() {
        let topBar = TabBarPlacement.topBar
        let sidebar = TabBarPlacement.sidebar
        let bottomBar = TabBarPlacement.bottomBar
        let ornament = TabBarPlacement.ornament
        let pageIndicator = TabBarPlacement.pageIndicator

        #expect(topBar == .topBar)
        #expect(sidebar == .sidebar)
        #expect(topBar != sidebar)

        var set = Set<TabBarPlacement>()
        set.insert(topBar)
        set.insert(sidebar)
        set.insert(bottomBar)
        set.insert(ornament)
        set.insert(pageIndicator)
        #expect(set.count == 5)
    }

    @Test("AdaptableTabBarPlacement values and hashing")
    func testAdaptableTabBarPlacement() {
        let auto = AdaptableTabBarPlacement.automatic
        let tabBar = AdaptableTabBarPlacement.tabBar
        let sidebar = AdaptableTabBarPlacement.sidebar

        #expect(auto == .automatic)
        #expect(tabBar == .tabBar)
        #expect(auto != tabBar)

        var set = Set<AdaptableTabBarPlacement>()
        set.insert(auto)
        set.insert(tabBar)
        set.insert(sidebar)
        #expect(set.count == 3)
    }

    @Test("TabViewBottomAccessoryPlacement enum values and environment")
    func testTabViewBottomAccessoryPlacement() {
        let inline = TabViewBottomAccessoryPlacement.inline
        let expanded = TabViewBottomAccessoryPlacement.expanded

        #expect(inline == .inline)
        #expect(expanded == .expanded)
        #expect(inline != expanded)

        var set = Set<TabViewBottomAccessoryPlacement>()
        set.insert(inline)
        set.insert(expanded)
        #expect(set.count == 2)

        var env = EnvironmentValues()
        #expect(env.tabViewBottomAccessoryPlacement == nil)
        env.tabViewBottomAccessoryPlacement = .expanded
        #expect(env.tabViewBottomAccessoryPlacement == .expanded)
    }

    @Test("PreviewPlatform enum values and hashing")
    func testPreviewPlatform() {
        let ios = PreviewPlatform.iOS
        let macos = PreviewPlatform.macOS
        let tvos = PreviewPlatform.tvOS
        let watchos = PreviewPlatform.watchOS

        #expect(ios == .iOS)
        #expect(macos == .macOS)
        #expect(ios != macos)

        var set = Set<PreviewPlatform>()
        set.insert(ios)
        set.insert(macos)
        set.insert(tvos)
        set.insert(watchos)
        #expect(set.count == 4)
    }

    @Test("TextSelectionAffinity enum values and view modifier")
    @MainActor
    func testTextSelectionAffinity() {
        let auto = TextSelectionAffinity.automatic
        let up = TextSelectionAffinity.upstream
        let down = TextSelectionAffinity.downstream

        #expect(auto == .automatic)
        #expect(up == .upstream)
        #expect(down == .downstream)
        #expect(up != down)

        let view = Text("Test").textSelectionAffinity(.downstream)
        #expect(view != nil)
    }

    @Test("_ScrollViewAnimationMode enum and Transaction property")
    func testScrollViewAnimationMode() {
        let never = _ScrollViewAnimationMode.never
        let discrete = _ScrollViewAnimationMode.discreteChanges
        let always = _ScrollViewAnimationMode.always

        #expect(never == .never)
        #expect(discrete == .discreteChanges)
        #expect(always == .always)
        #expect(never != always)

        var transaction = Transaction()
        #expect(transaction._scrollViewAnimates == .never)
        transaction._scrollViewAnimates = .always
        #expect(transaction._scrollViewAnimates == .always)
    }
}
