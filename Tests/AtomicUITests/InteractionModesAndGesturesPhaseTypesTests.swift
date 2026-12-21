import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Interaction Modes and Gestures Phase Types Tests")
@MainActor
struct InteractionModesAndGesturesPhaseTypesTests {

    @Test("EditMode cases and isEditing property")
    func editModeBasics() {
        let inactive = EditMode.inactive
        let transient = EditMode.transient
        let active = EditMode.active

        #expect(inactive.isEditing == false)
        #expect(transient.isEditing == true)
        #expect(active.isEditing == true)
    }

    @Test("PencilSqueezeGesturePhase cases")
    func pencilSqueezeGesturePhaseBasics() {
        let began = PencilSqueezeGesturePhase.began
        let changed = PencilSqueezeGesturePhase.changed
        let ended = PencilSqueezeGesturePhase.ended
        let cancelled = PencilSqueezeGesturePhase.cancelled

        #expect(began != changed)
        #expect(ended != cancelled)
    }

    @Test("MoveCommandDirection cases")
    func moveCommandDirectionBasics() {
        let up = MoveCommandDirection.up
        let down = MoveCommandDirection.down
        let left = MoveCommandDirection.left
        let right = MoveCommandDirection.right

        #expect(up != down)
        #expect(left != right)
    }

    @Test("DigitalCrownRotationalSensitivity cases")
    func digitalCrownRotationalSensitivityBasics() {
        let low = DigitalCrownRotationalSensitivity.low
        let medium = DigitalCrownRotationalSensitivity.medium
        let high = DigitalCrownRotationalSensitivity.high

        #expect(low != medium)
        #expect(medium != high)
    }

    @Test("SquareAzimuth cases")
    func squareAzimuthBasics() {
        let north = SquareAzimuth.north
        let east = SquareAzimuth.east
        let south = SquareAzimuth.south
        let west = SquareAzimuth.west

        #expect(north != east)
        #expect(south != west)
    }

    @Test("AccessibilityZoomGestureAction properties")
    func accessibilityZoomGestureActionBasics() {
        let action = AccessibilityZoomGestureAction(scale: 2.0)
        #expect(action.scale == 2.0)
    }

    @Test("AnimationTimelineSchedule properties")
    func animationTimelineScheduleBasics() {
        let schedule = AnimationTimelineSchedule()
        #expect(type(of: schedule) == AnimationTimelineSchedule.self)
    }
}
