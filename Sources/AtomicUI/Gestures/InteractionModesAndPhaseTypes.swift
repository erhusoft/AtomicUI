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

// MARK: - AnimationTimelineSchedule

/// A timeline schedule driven by ongoing animations (`SwiftUI.AnimationTimelineSchedule`).
///
/// Its entries are spaced by `minimumInterval`, which is 1/120 s when there is none. There are none when it is paused, or
/// when updates are to be few.
public struct AnimationTimelineSchedule: TimelineSchedule, Sendable, Equatable {
    public var minimumInterval: Double?
    public var paused: Bool

    public init(minimumInterval: Double? = nil, paused: Bool = false) {
        self.minimumInterval = minimumInterval
        self.paused = paused
    }

    public func entries(from start: Date, mode: TimelineScheduleMode = .normal) -> Entries {
        Entries(upcoming: paused || mode == .lowFrequency ? nil : start, interval: minimumInterval ?? 1.0 / 120)
    }

    /// An endless sequence of evenly spaced dates, or an empty one.
    public struct Entries: Sequence, IteratorProtocol, Sendable {
        var upcoming: Date?
        let interval: TimeInterval

        public mutating func next() -> Date? {
            defer { upcoming = upcoming?.addingTimeInterval(interval) }
            return upcoming
        }
    }
}

extension TimelineSchedule where Self == AnimationTimelineSchedule {
    /// A schedule that updates as often as frames are drawn.
    public static var animation: AnimationTimelineSchedule { AnimationTimelineSchedule() }

    /// A schedule that updates at most once per `minimumInterval`.
    public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule {
        AnimationTimelineSchedule(minimumInterval: minimumInterval, paused: paused)
    }
}
