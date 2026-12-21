import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Navigation and Transition Styles Tests")
@MainActor
struct NavigationAndTransitionStylesTests {

    // 1. NavigationSplitViewStyle
    @Test("NavigationSplitViewStyle implementations")
    func navigationSplitViewStyleBasics() {
        let automatic = AutomaticNavigationSplitViewStyle()
        let balanced = BalancedNavigationSplitViewStyle()
        let prominent = ProminentDetailNavigationSplitViewStyle()
        let config = NavigationSplitViewStyleConfiguration()

        #expect(type(of: automatic) == AutomaticNavigationSplitViewStyle.self)
        #expect(type(of: balanced) == BalancedNavigationSplitViewStyle.self)
        #expect(type(of: prominent) == ProminentDetailNavigationSplitViewStyle.self)
        #expect(type(of: config) == NavigationSplitViewStyleConfiguration.self)

        let split = NavigationSplitView(sidebar: { Text("Sidebar") }, detail: { Text("Detail") })
            .navigationSplitViewStyle(.balanced)
        #expect(split != nil)
    }

    // 2. NavigationViewStyle
    @Test("NavigationViewStyle implementations")
    func navigationViewStyleBasics() {
        let defaultStyle = DefaultNavigationViewStyle()
        let stack = StackNavigationViewStyle()
        let column = ColumnNavigationViewStyle()
        let doubleColumn = DoubleColumnNavigationViewStyle()
        let config = _NavigationViewStyleConfiguration()

        #expect(type(of: defaultStyle) == DefaultNavigationViewStyle.self)
        #expect(type(of: stack) == StackNavigationViewStyle.self)
        #expect(type(of: column) == ColumnNavigationViewStyle.self)
        #expect(type(of: doubleColumn) == DoubleColumnNavigationViewStyle.self)
        #expect(type(of: config) == _NavigationViewStyleConfiguration.self)
    }

    // 3. NavigationTransition & ZoomNavigationTransition
    @Test("NavigationTransition and ZoomNavigationTransition")
    func navigationTransitionBasics() {
        let automatic = AutomaticNavigationTransition()
        let zoom = ZoomNavigationTransition()
        let inputs = _NavigationTransitionInputs()
        let outputs = _NavigationTransitionOutputs()

        #expect(type(of: automatic) == AutomaticNavigationTransition.self)
        #expect(type(of: zoom) == ZoomNavigationTransition.self)
        #expect(type(of: inputs) == _NavigationTransitionInputs.self)
        #expect(type(of: outputs) == _NavigationTransitionOutputs.self)
    }

    // 4. MatchedTransitionSourceConfiguration
    @Test("MatchedTransitionSourceConfiguration implementations")
    func matchedTransitionSourceConfigBasics() {
        let empty = EmptyMatchedTransitionSourceConfiguration()
        let resolved = _ResolvedMatchedTransitionSourceConfiguration()

        #expect(type(of: empty) == EmptyMatchedTransitionSourceConfiguration.self)
        #expect(type(of: resolved) == _ResolvedMatchedTransitionSourceConfiguration.self)
    }
}
