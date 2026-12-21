import Testing
import AtomicUI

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
}
