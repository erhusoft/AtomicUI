/// A gesture that succeeds when the user presses for a minimum duration.
public struct LongPressGesture: Gesture {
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

extension View {
    /// Adds an action to perform when this view recognizes a long press gesture.
    public func onLongPressGesture(
        minimumDuration: Double = 0.5,
        maximumDistance: Double = 10,
        perform action: @escaping () -> Void
    ) -> ModifiedContent<Self, AddGestureModifier<_EndedGesture<LongPressGesture>>> {
        gesture(
            LongPressGesture(minimumDuration: minimumDuration, maximumDistance: maximumDistance)
                .onEnded { _ in action() }
        )
    }
}
