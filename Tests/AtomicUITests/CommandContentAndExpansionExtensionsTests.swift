import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI

@Suite("Command Content, Expansion State, and Nested Collections Batch 61 Tests")
@MainActor
struct CommandContentAndExpansionExtensionsTests {

    @Test("Test ExpansionState Enum")
    func testExpansionState() {
        let collapsed = ExpansionState.collapsed
        let expanded = ExpansionState.expanded
        #expect(collapsed != expanded)
        #expect(collapsed.description == "collapsed")
        #expect(expanded.description == "expanded")
    }

    @Test("Test LimitedAvailabilityCommandContent and Storage")
    func testLimitedAvailabilityCommandContent() {
        let storage = LimitedAvailabilityCommandContentStorageBase()
        let commandContent = LimitedAvailabilityCommandContent(storage: storage)
        _ = type(of: commandContent.body)
    }

    @Test("Test SpatialEventCollection Nested Types: ID, Kind, InputDevicePose")
    func testSpatialEventNestedTypes() {
        let eventID = SpatialEventCollection.Event.ID()
        let pose = SpatialEventCollection.Event.InputDevicePose(position: CGPoint(x: 10, y: 20))
        let event = SpatialEventCollection.Event(id: eventID, kind: .pointer, location: CGPoint(x: 5, y: 15), devicePose: pose)

        #expect(event.kind == .pointer)
        #expect(event.location.x == 5)
        #expect(event.devicePose.position.y == 20)
    }

    @Test("Test TextSelection Indices")
    func testTextSelectionIndices() {
        let text = "Hello world"
        let range = text.startIndex..<text.index(text.startIndex, offsetBy: 5)
        #expect(TextSelection(range: range).indices == .selection(range))
        #expect(TextSelection(ranges: RangeSet(range)).indices == .multiSelection(RangeSet(range)))
    }

    @Test("Test Binding Toggle Extension")
    func testBindingToggle() {
        var flag = false
        let binding = Binding(get: { flag }, set: { flag = $0 })
        binding.toggle()
        #expect(binding.wrappedValue == true)
        binding.toggle()
        #expect(binding.wrappedValue == false)
    }

    @Test("Test IsLinkedGroupTraitKey Parity")
    func testIsLinkedGroupTraitKey() {
        #expect(IsLinkedGroupTraitKey.defaultValue == false)
    }
}
