#if canImport(AppKit)
import AppKit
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

    private func navigationDividers<V: View>(in screen: Screen<V>) throws -> [LayoutPoint] {
        let host = try #require(screen.hosting.graphHost)
        return screen.hosting.presentedItems.compactMap { item in
            // The sidebar has a faint shadow beside its line.
            guard case .fillRect(_, _, _, let alpha)? = item.content, alpha > 0.05,
                  item.size.width == 1, item.size.height > 20 else { return nil }
            let point = LayoutPoint(x: item.frame.x + 0.5, y: item.frame.y + item.size.height / 2)
            return host.cursor(at: point) == .resizeLeftRight ? point : nil
        }.sorted { $0.x < $1.x }
    }

    private func drag<V: View>(_ screen: Screen<V>, from: LayoutPoint, to: LayoutPoint) throws {
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(.down(from, time: 0)))
        #expect(host.send(.move(to, time: 0.1)))
        screen.settle()
        #expect(host.send(.up(to, time: 0.2)))
        screen.settle()
    }

    @Test func galleryDividerTracksEveryMouseEventWithoutWaitingForGeometryObservers() throws {
        let screen = Screen(ScrollView {
            HStack {
                HSplitView {
                    Text("Left").frame(maxWidth: .infinity, maxHeight: .infinity)
                    Text("Right").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(width: 180, height: 76)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray, lineWidth: 1))
                Text("No Results").frame(width: 200, height: 76)
            }
            .lineLimit(1)
        }, width: 500, height: 240)
        let start = try divider(in: screen, axis: .horizontal)

        func send(_ type: NSEvent.EventType, displacement: Double) throws {
            let position = screen.hosting.convert(NSPoint(x: start.x + displacement, y: start.y), to: nil)
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: position, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            switch type {
            case .leftMouseDown: screen.hosting.mouseDown(with: event)
            case .leftMouseDragged: screen.hosting.mouseDragged(with: event)
            case .leftMouseUp: screen.hosting.mouseUp(with: event)
            default: break
            }
        }

        try send(.leftMouseDown, displacement: 0)
        for distance in [6.0, 12, 18, 24, 30, 36, 42, 52, 30, -60, -30] {
            try send(.leftMouseDragged, displacement: distance)
            let expected = min(45, max(-46, distance))
            let actual = try divider(in: screen, axis: .horizontal).x - start.x
            #expect(abs(actual - expected) < 1, "drag \(distance) pt: expected \(expected) pt, got \(actual) pt")
        }
        try send(.leftMouseUp, displacement: -30)
        #expect(abs(try divider(in: screen, axis: .horizontal).x - start.x + 30) < 1)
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

    @Test func navigationContentResizesIndependentlyAndPreservesBothMinimums() throws {
        let screen = Screen(NavigationSplitView {
            Text("Sidebar").navigationSplitViewColumnWidth(min: 120, ideal: 180, max: 240)
        } content: {
            Text("Content").navigationSplitViewColumnWidth(min: 170, ideal: 230, max: 350)
        } detail: {
            Text("Detail").navigationSplitViewColumnWidth(min: 190, ideal: 260)
        }, width: 650, height: 200)
        let start = try navigationDividers(in: screen)
        try #require(start.count == 2)
        #expect(start[0].x == 180.5)
        #expect(start[1].x == 411.5)
        let host = try #require(screen.hosting.graphHost)
        let grab = LayoutPoint(x: start[1].x - 3, y: start[1].y)
        #expect(host.cursor(at: grab) == .resizeLeftRight)

        // Detail is limited by the available width, even though content allows up to 350.
        try drag(screen, from: grab, to: LayoutPoint(x: 620, y: grab.y))
        let atMaximum = try navigationDividers(in: screen)
        try #require(atMaximum.count == 2)
        #expect(atMaximum[0].x == start[0].x)
        #expect(atMaximum[1].x == 459.5)

        try drag(screen, from: atMaximum[0], to: LayoutPoint(x: atMaximum[0].x + 30, y: grab.y))
        let afterSidebarDrag = try navigationDividers(in: screen)
        try #require(afterSidebarDrag.count == 2)
        #expect(afterSidebarDrag[0].x == 210.5)
        #expect(afterSidebarDrag[1].x == atMaximum[1].x)

        try drag(screen, from: afterSidebarDrag[1], to: LayoutPoint(x: 245, y: grab.y))
        let atMinimum = try navigationDividers(in: screen)
        try #require(atMinimum.count == 2)
        #expect(atMinimum[0].x == afterSidebarDrag[0].x)
        #expect(atMinimum[1].x - atMinimum[0].x == 171)
    }

    @Test func navigationContentRespectsItsMaximumAndStartsBelowTheTitlebar() throws {
        let screen = Screen(NavigationSplitView {
            Text("Sidebar")
        } content: {
            Text("Content").navigationSplitViewColumnWidth(min: 160, ideal: 225, max: 290)
        } detail: {
            Text("Detail")
        }
        .environment(\._isSceneRoot, true), width: 820, height: 280)
        let start = try navigationDividers(in: screen)
        try #require(start.count == 2)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.cursor(at: LayoutPoint(x: start[0].x, y: 10)) == .resizeLeftRight)
        #expect(host.cursor(at: LayoutPoint(x: start[1].x, y: 10)) == .arrow)
        try drag(screen, from: start[1], to: LayoutPoint(x: 620, y: start[1].y))
        let maximum = try navigationDividers(in: screen)
        try #require(maximum.count == 2)
        #expect(maximum[1].x - maximum[0].x == 291)
    }

    private final class VisibilityBox { var value = NavigationSplitViewVisibility.automatic; var changes = 0 }

    private func split(_ box: VisibilityBox, sized: Bool = false) -> some View {
        let binding = Binding(get: { box.value }, set: { box.value = $0; box.changes += 1 })
        return NavigationSplitView(columnVisibility: binding) {
            if sized {
                Color.gray.navigationSplitViewColumnWidth(min: 100, ideal: 160, max: 260)
            } else {
                Color.gray
            }
        } detail: {
            Color.white
        }
    }

    @Test func sidebarDividerClosesThenReopensTheSidebarBeforeItIsLetGo() throws {
        let box = VisibilityBox()
        let screen = Screen(split(box), width: 600, height: 300)
        // A visibility left to the split view is `all` once it is laid out.
        #expect(box.value.kind == .all)
        let start = try divider(in: screen, axis: .horizontal)
        #expect(abs(start.x - 140.5) < 1)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(.down(start, time: 0)))
        // Narrower than it can be is still as narrow as it can be, until less than half of that is asked.
        #expect(host.send(.move(LayoutPoint(x: start.x - 70, y: start.y), time: 0.1)))
        screen.settle()
        #expect(box.value.kind == .all)
        #expect(host.send(.move(LayoutPoint(x: start.x - 71, y: start.y), time: 0.2)))
        screen.settle()
        #expect(box.value.kind == .detailOnly)
        // Still held: back to half of the width it likes brings it back.
        #expect(host.send(.move(LayoutPoint(x: start.x - 71, y: start.y), time: 0.3)))
        #expect(host.send(.move(LayoutPoint(x: start.x - 70, y: start.y), time: 0.4)))
        screen.settle()
        #expect(box.value.kind == .all)
        #expect(host.send(.move(LayoutPoint(x: start.x + 20, y: start.y), time: 0.5)))
        screen.settle()
        #expect(host.send(.up(LayoutPoint(x: start.x + 20, y: start.y), time: 0.6)))
        screen.settle()
        #expect(abs(try divider(in: screen, axis: .horizontal).x - 160.5) < 1)
    }

    @Test func closedSidebarComesBackAtHalfOfItsIdealWidthAndKeepsItsMinimum() throws {
        let box = VisibilityBox()
        let screen = Screen(split(box, sized: true), width: 600, height: 300)
        let start = try divider(in: screen, axis: .horizontal)
        #expect(abs(start.x - 160.5) < 1)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(.down(start, time: 0)))
        // Half of the minimum of 100 still shows it; less closes it.
        #expect(host.send(.move(LayoutPoint(x: start.x - 110, y: start.y), time: 0.1)))
        screen.settle()
        #expect(box.value.kind == .all)
        #expect(host.send(.move(LayoutPoint(x: start.x - 111, y: start.y), time: 0.2)))
        screen.settle()
        #expect(box.value.kind == .detailOnly)
        // It does not come back at half of its minimum, only at half of the width of 160 it likes.
        #expect(host.send(.move(LayoutPoint(x: start.x - 81, y: start.y), time: 0.3)))
        screen.settle()
        #expect(box.value.kind == .detailOnly)
        #expect(host.send(.move(LayoutPoint(x: start.x - 80, y: start.y), time: 0.4)))
        screen.settle()
        #expect(box.value.kind == .all)
        #expect(host.send(.up(LayoutPoint(x: start.x - 80, y: start.y), time: 0.5)))
        screen.settle()
        #expect(abs(try divider(in: screen, axis: .horizontal).x - 100.5) < 1)
    }

    @Test func sidebarClosedByDraggingCannotBeDraggedOutFromTheEdge() throws {
        let box = VisibilityBox()
        let screen = Screen(split(box), width: 600, height: 300)
        let start = try divider(in: screen, axis: .horizontal)
        try drag(screen, from: start, to: LayoutPoint(x: start.x - 120, y: start.y))
        #expect(box.value.kind == .detailOnly)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.cursor(at: LayoutPoint(x: 1, y: start.y)) != .resizeLeftRight)
        _ = host.send(.down(LayoutPoint(x: 1, y: start.y), time: 1))
        _ = host.send(.move(LayoutPoint(x: 200, y: start.y), time: 1.1))
        _ = host.send(.up(LayoutPoint(x: 200, y: start.y), time: 1.2))
        screen.settle()
        #expect(box.value.kind == .detailOnly)
    }

    @Test func sidebarWithoutAMaximumTakesAllTheRoomTheDetailLeaves() throws {
        let box = VisibilityBox()
        let screen = Screen(split(box), width: 600, height: 300)
        let start = try divider(in: screen, axis: .horizontal)
        try drag(screen, from: start, to: LayoutPoint(x: 700, y: start.y))
        #expect(abs(try divider(in: screen, axis: .horizontal).x - 599.5) < 1)
    }

    @Test func sidebarDividerTakesTheClickThatBringsItsWindowToTheFront() throws {
        let box = VisibilityBox()
        let screen = Screen(split(box), width: 600, height: 300)
        let start = try divider(in: screen, axis: .horizontal)
        let place = screen.hosting.convert(NSPoint(x: start.x, y: start.y), to: nil)
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: place, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        #expect(screen.hosting.acceptsFirstMouse(for: event))
    }

    @Test func automaticVisibilityIsDoubleColumnLeftToTheSplitView() {
        let automatic = NavigationSplitViewVisibility.automatic
        #expect(automatic == .doubleColumn)
        #expect(automatic != .all)
        #expect(automatic != .detailOnly)
        #expect(Set([automatic, .doubleColumn]).count == 1)
        #expect(automatic.kind == .automatic)
    }
}
#endif
