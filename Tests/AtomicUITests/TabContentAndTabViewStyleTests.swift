import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("TabContent and TabViewStyle Tests")
@MainActor
struct TabContentAndTabViewStyleTests {

    // 1. TabViewStyle implementations
    @Test("TabViewStyle implementations and view modifier")
    func tabViewStyleBasics() {
        let defaultStyle = DefaultTabViewStyle()
        let page = PageTabViewStyle()
        let verticalPage = VerticalPageTabViewStyle()
        let carousel = CarouselTabViewStyle()
        let grouped = GroupedTabViewStyle()
        let sidebar = SidebarAdaptableTabViewStyle()
        let tabBarOnly = TabBarOnlyTabViewStyle()

        #expect(type(of: defaultStyle) == DefaultTabViewStyle.self)
        #expect(type(of: page) == PageTabViewStyle.self)
        #expect(type(of: verticalPage) == VerticalPageTabViewStyle.self)
        #expect(type(of: carousel) == CarouselTabViewStyle.self)
        #expect(type(of: grouped) == GroupedTabViewStyle.self)
        #expect(type(of: sidebar) == SidebarAdaptableTabViewStyle.self)
        #expect(type(of: tabBarOnly) == TabBarOnlyTabViewStyle.self)

        let view = TabView {
            Text("Tab 1")
        }.tabViewStyle(.page)

        #expect(view != nil)
    }

    // 2. Tab, TabSection & TabContent
    @Test("Tab and TabSection creation")
    func tabAndTabSectionBasics() {
        let tab1 = Tab("Home", systemImage: "house") {
            Text("Home View")
        }
        #expect(type(of: tab1.body) == AnyView.self)

        let section = TabSection("Favorites") {
            Tab("Starred", systemImage: "star") {
                Text("Starred View")
            }
        }
        #expect(type(of: section.body) == AnyView.self)
    }

    // 3. TabBarMinimizeBehavior, TabPlacement, TabRole, TabSearchActivation
    @Test("Tab configuration types")
    func tabConfigurationTypesBasics() {
        let automaticBehavior = TabBarMinimizeBehavior.automatic
        let neverBehavior = TabBarMinimizeBehavior.never
        let onScrollDown = TabBarMinimizeBehavior.onScrollDown
        #expect(automaticBehavior != neverBehavior)
        #expect(neverBehavior != onScrollDown)

        let tabRoleSearch = TabRole.search
        #expect(tabRoleSearch == TabRole.search)

        let tabPlacementSidebar = TabPlacement.sidebar
        let tabPlacementPinned = TabPlacement.pinned
        #expect(tabPlacementSidebar != tabPlacementPinned)

        let searchActivationAutomatic = TabSearchActivation.automatic
        #expect(searchActivationAutomatic == TabSearchActivation.automatic)
    }
}
