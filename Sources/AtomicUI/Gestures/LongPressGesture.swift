/// A gesture that succeeds when the user presses for a minimum duration.
public struct LongPressGesture: _RemoveGlobalActorIsolation, Gesture, _LongPressProviding {
    var pressing: (Bool) -> Void = { _ in }

    public var _longPress: _LongPressSettings {
        _LongPressSettings(duration: minimumDuration, distance: maximumDistance, pressing: pressing)
    }
    public typealias Value = Bool
    public typealias Body = Never

    /// The minimum duration in seconds that the press must last.
    public var minimumDuration: Double

    /// The maximum distance in points that the pointer can move before failing.
    public var maximumDistance: Double

    /// Creates a long-press gesture with a duration and distance threshold.
    public init(minimumDuration: Double = 0.5, maximumDistance: Double = 10) {
        self.minimumDuration = minimumDuration
        self.maximumDistance = maximumDistance
    }
}

nonisolated extension View {
    /// Adds an action to perform when this view recognizes a long press gesture.
    public func onLongPressGesture(
        minimumDuration: Double = 0.5,
        maximumDistance: Double = 10,
        pressing: ((Bool) -> Void)? = nil,
        perform action: @escaping () -> Void
    ) -> ModifiedContent<Self, AddGestureModifier<_EndedGesture<LongPressGesture>>> {
        var longPress = LongPressGesture(minimumDuration: minimumDuration, maximumDistance: maximumDistance)
        longPress.pressing = pressing ?? { _ in }
        return gesture(longPress.onEnded { _ in action() })
    }
}
