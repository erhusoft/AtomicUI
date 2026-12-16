import Foundation
import AtomicCore

// MARK: - EditMode

/// The mode of a view that indicates whether users can edit its contents (`SwiftUI.EditMode`).
public enum EditMode: Equatable, Hashable, Sendable {
    case inactive
    case transient
    case active

    public var isEditing: Bool {
        self != .inactive
    }
}

// MARK: - PencilSqueezeGesturePhase

/// The phases of a pencil squeeze gesture (`SwiftUI.PencilSqueezeGesturePhase`).
public enum PencilSqueezeGesturePhase: Equatable, Hashable, Sendable {
    case began
    case changed
    case ended
    case cancelled
}

// MARK: - MoveCommandDirection

/// The direction of a move command (`SwiftUI.MoveCommandDirection`).
public enum MoveCommandDirection: Equatable, Hashable, Sendable {
    case up
    case down
    case left
    case right
}

// MARK: - DigitalCrownRotationalSensitivity

/// The sensitivity of digital crown rotation (`SwiftUI.DigitalCrownRotationalSensitivity`).
public enum DigitalCrownRotationalSensitivity: Equatable, Hashable, Sendable {
    case low
    case medium
    case high
}

// MARK: - SquareAzimuth

/// The compass quadrant of a touch or pointer angle (`SwiftUI.SquareAzimuth`).
public enum SquareAzimuth: Equatable, Hashable, Sendable {
    case north
    case east
    case south
    case west
}

// MARK: - AccessibilityZoomGestureAction

/// An action that performs a zoom gesture on an accessibility element (`SwiftUI.AccessibilityZoomGestureAction`).
public struct AccessibilityZoomGestureAction: Equatable, Sendable {
    public var scale: AtomicCore.CGFloat

    public init(scale: AtomicCore.CGFloat = 1.0) {
        self.scale = scale
    }
}

// MARK: - AnimationTimelineSchedule

/// A timeline schedule driven by ongoing animations (`SwiftUI.AnimationTimelineSchedule`).
public struct AnimationTimelineSchedule: Sendable, Equatable {
    public init() {}
}
