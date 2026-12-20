import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@MainActor @Suite(.serialized) struct ResizableSplitTests {
    private func divider<V: View>(in screen: Screen<V>, axis: Axis) throws -> LayoutPoint {
        let line = try #require(screen.hosting.presentedItems.first { item in
            guard case .fillRect? = item.content else { return false }
            return axis == .horizontal ? item.size.width == 1 && item.size.height > 20
                : item.size.height == 1 && item.size.width > 20
        })
        return LayoutPoint(x: line.frame.x + line.size.width / 2, y: line.frame.y + line.size.height / 2)
    }

    private func drag<V: View>(_ screen: Screen<V>, from: LayoutPoint, to: LayoutPoint) throws {
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(.down(from, time: 0)))
        #expect(host.send(.move(to, time: 0.1)))
        screen.settle()
        #expect(host.send(.up(to, time: 0.2)))
        screen.settle()
    }

    @Test func horizontalAndVerticalDividersMove() throws {
        let horizontal = Screen(HSplitView {
            Text("A").frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("B").frame(maxWidth: .infinity, maxHeight: .infinity)
        }, width: 240, height: 160)
        let vertical = Screen(VSplitView {
            Text("A").frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("B").frame(maxWidth: .infinity, maxHeight: .infinity)
        }, width: 240, height: 160)
        let h = try divider(in: horizontal, axis: .horizontal)
        let v = try divider(in: vertical, axis: .vertical)
        let offLine = LayoutPoint(x: h.x - 2, y: h.y)
        #expect(horizontal.hosting.graphHost?.cursor(at: offLine) == .resizeLeftRight)
        #expect(vertical.hosting.graphHost?.cursor(at: v) == .resizeUpDown)
        try drag(horizontal, from: offLine, to: LayoutPoint(x: offLine.x + 28, y: offLine.y))
        try drag(vertical, from: v, to: LayoutPoint(x: v.x, y: v.y + 20))
        #expect(abs(try divider(in: horizontal, axis: .horizontal).x - h.x - 28) < 1)
        #expect(abs(try divider(in: vertical, axis: .vertical).y - v.y - 20) < 1)
    }

    @Test func splitPanelsHonorTheirExplicitMinimums() throws {
        let screen = Screen(HSplitView {
            Text("A").frame(minWidth: 100, maxWidth: .infinity, maxHeight: .infinity)
            Text("B").frame(minWidth: 85, maxWidth: .infinity, maxHeight: .infinity)
        }, width: 240, height: 160)
        let start = try divider(in: screen, axis: .horizontal)
        try drag(screen, from: start, to: LayoutPoint(x: 40, y: start.y))
        let minimum = try divider(in: screen, axis: .horizontal)
        #expect(abs(minimum.x - 100.5) < 1)
        try drag(screen, from: minimum, to: LayoutPoint(x: 230, y: minimum.y))
        #expect(abs(try divider(in: screen, axis: .horizontal).x - 154.5) < 1)
    }

    @Test func navigationSidebarHonorsItsConfiguredBounds() throws {
        let screen = Screen(NavigationSplitView {
            Text("Sidebar").navigationSplitViewColumnWidth(min: 120, ideal: 180, max: 210)
        } detail: {
            Text("Detail")
        }, width: 440, height: 160)
        let start = try divider(in: screen, axis: .horizontal)
        #expect(abs(start.x - 180.5) < 1)
        try drag(screen, from: start, to: LayoutPoint(x: 300, y: start.y))
        let maximum = try divider(in: screen, axis: .horizontal)
        #expect(abs(maximum.x - 210.5) < 1)
        try drag(screen, from: maximum, to: LayoutPoint(x: 80, y: maximum.y))
        #expect(abs(try divider(in: screen, axis: .horizontal).x - 120.5) < 1)
    }
}
