import Testing
@testable import AtomicUI
#if os(macOS)
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
#endif

@Suite("AtomicUIGestureTests")
@MainActor
struct AtomicUIGestureTests {
    @Test
    func testDragGestureDefaultsAndValue() {
        let drag = DragGesture()
        #expect(drag.minimumDistance == 10.0)

        let customDrag = DragGesture(minimumDistance: 25.0)
        #expect(customDrag.minimumDistance == 25.0)

        let start = LayoutPoint(x: 10, y: 10)
        let current = LayoutPoint(x: 40, y: 50)
        let val = DragGesture.Value(location: current, startLocation: start)
        #expect(val.translation.width == 30.0)
        #expect(val.translation.height == 40.0)
        #expect(val.predictedEndLocation.x == 40.0)
        #expect(val.predictedEndTranslation.width == 30.0)

        let changed = drag.onChanged { v in
            _ = v.translation
        }
        _ = changed
    }

    @Test
    func testPlatformLocationPropertiesWriteBackToGestureValues() {
        var drag = DragGesture.Value()
        drag.location = .init(x: 4, y: 6)
        drag.location.x = -3
        drag.startLocation.y = 10
        #expect(drag.translation.width == -3)
        #expect(drag.translation.height == -4)
        #expect(drag.predictedEndLocation.x == -3)

        var event = SpatialEventCollection.Event(location: .init(x: 8, y: 9),
                                                devicePose: .init(position: .init(x: 3, y: 5)))
        event.location.y = -2
        event.devicePose.position.x = 12
        #expect(event.location.y == -2)
        #expect(event.devicePose.position.x == 12)
        #expect(Set([event, event]).count == 1)
    }

    @Test
    func testLongPressGestureDefaults() {
        let lp = LongPressGesture()
        #expect(lp.minimumDuration == 0.5)
        #expect(lp.maximumDistance == 10.0)

        let customLP = LongPressGesture(minimumDuration: 1.2, maximumDistance: 15.0)
        #expect(customLP.minimumDuration == 1.2)
        #expect(customLP.maximumDistance == 15.0)
    }

    @Test
    @MainActor
    func testViewWithDragAndLongPress() {
        let view = Text("Hold or Drag")
            .onLongPressGesture {
                // Long press action
            }
            .gesture(DragGesture().onChanged { _ in })

        _ = view
    }

    #if os(macOS)
    @Test
    @MainActor
    func mouseDraggedWithContinuousHoverRunsSingleRenderPass() {
        final class Counter: @unchecked Sendable {
            var bodies = 0
            var hoverPoints = 0
        }

        struct DragAndHoverView: View {
            let counter: Counter
            @State private var offset: Double = 0
            @State private var hoveredX: Double = 0

            var body: some View {
                counter.bodies += 1
                return Color.blue
                    .frame(width: 200, height: 200)
                    .offset(x: offset, y: hoveredX * 0)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let pt) = phase {
                            counter.hoverPoints += 1
                            hoveredX = pt.x
                        }
                    }
                    .gesture(DragGesture(minimumDistance: 0).onChanged { val in
                        offset = val.translation.width
                    })
            }
        }

        let counter = Counter()
        let screen = Screen(DragAndHoverView(counter: counter), width: 200, height: 200)
        let hosting = screen.hosting
        let winNum = hosting.window?.windowNumber ?? 0

        let down = NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: NSPoint(x: 40, y: 100),
            modifierFlags: [],
            timestamp: 1.0,
            windowNumber: winNum,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 1
        )!
        hosting.mouseDown(with: down)

        let bodiesBeforeDrag = counter.bodies
        for step in 1...5 {
            let drag = NSEvent.mouseEvent(
                with: .leftMouseDragged,
                location: NSPoint(x: 40 + CGFloat(step * 10), y: 100),
                modifierFlags: [],
                timestamp: 1.0 + Double(step) * 0.016,
                windowNumber: winNum,
                context: nil,
                eventNumber: 1 + step,
                clickCount: 1,
                pressure: 1
            )!
            hosting.mouseDragged(with: drag)
        }
        let bodiesDuringDrag = counter.bodies - bodiesBeforeDrag

        let up = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: NSPoint(x: 90, y: 100),
            modifierFlags: [],
            timestamp: 1.2,
            windowNumber: winNum,
            context: nil,
            eventNumber: 10,
            clickCount: 1,
            pressure: 0
        )!
        hosting.mouseUp(with: up)

        // Each mouseDragged event must coalesce pointer + hover updates into a single renderPass (<= 5, not 10).
        #expect(counter.hoverPoints >= 5)
        #expect(bodiesDuringDrag == 5)
    }

    @Test
    @MainActor
    func mouseMovedAfterOrphanDragRefreshesHelpTags() {
        struct HelpDragView: View {
            @State private var dragged = false

            var body: some View {
                Color.blue
                    .frame(width: 100, height: 100)
                    .help(dragged ? "After" : "Before")
                    .gesture(DragGesture(minimumDistance: 5).onChanged { _ in dragged = true })
            }
        }

        let screen = Screen(HelpDragView(), width: 100, height: 100)
        let hosting = screen.hosting
        let winNum = hosting.window?.windowNumber ?? 0
        #expect(hosting.helpTags.map(\.text) == ["Before"])

        let down = NSEvent.mouseEvent(with: .leftMouseDown, location: NSPoint(x: 20, y: 20), modifierFlags: [], timestamp: 1.0, windowNumber: winNum, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        let drag = NSEvent.mouseEvent(with: .leftMouseDragged, location: NSPoint(x: 40, y: 20), modifierFlags: [], timestamp: 1.02, windowNumber: winNum, context: nil, eventNumber: 2, clickCount: 1, pressure: 1)!
        hosting.mouseDown(with: down)
        hosting.mouseDragged(with: drag)
        // Tooltips are deferred while dragging.
        #expect(hosting.helpTags.map(\.text) == ["Before"])

        // Even without a matching mouseUp, a subsequent mouseMoved must reset drag state and refresh tooltips.
        let moved = NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: 50, y: 20), modifierFlags: [], timestamp: 1.05, windowNumber: winNum, context: nil, eventNumber: 3, clickCount: 0, pressure: 0)!
        hosting.mouseMoved(with: moved)
        #expect(hosting.helpTags.map(\.text) == ["After"])
    }
    #endif
}
