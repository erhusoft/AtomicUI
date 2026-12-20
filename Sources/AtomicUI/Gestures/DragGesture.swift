import Foundation
import AtomicCore

/// A dragging motion that invokes an action as a drag-based gesture recognizes.
public struct DragGesture: _GestureRecognitionProviding {
    /// The value of a drag gesture.
    public struct Value: Equatable, Sendable {
        /// The time associated with the current drag event.
        public var time: Date

        /// The location of the current drag event.
        public var location: LayoutPoint

        /// The location of the first drag event.
        public var startLocation: LayoutPoint

        /// The total translation from the start of the drag gesture to the current event.
        public var translation: LayoutSize {
            LayoutSize(width: location.x - startLocation.x, height: location.y - startLocation.y)
        }

        /// A predicted end location for the drag gesture in points.
        public var predictedEndLocation: LayoutPoint {
            location
        }

        /// A predicted end translation for the drag gesture in points.
        public var predictedEndTranslation: LayoutSize {
            translation
        }

        public init(
            time: Date = Date(),
            location: LayoutPoint = .zero,
            startLocation: LayoutPoint = .zero
        ) {
            self.time = time
            self.location = location
            self.startLocation = startLocation
        }
    }

    public typealias Body = Never

    /// The minimum dragging distance for the gesture to succeed.
    public var minimumDistance: Double
    public var coordinateSpace: CoordinateSpace

    /// Creates a dragging gesture with the minimum distance.
    public init(minimumDistance: Double = 10, coordinateSpace: CoordinateSpace = .local) {
        self.minimumDistance = minimumDistance
        self.coordinateSpace = coordinateSpace
    }

    public init(minimumDistance: Double = 10, coordinateSpace: some CoordinateSpaceProtocol) {
        self.init(minimumDistance: minimumDistance, coordinateSpace: coordinateSpace.coordinateSpace)
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .drag(minimumDistance: minimumDistance, coordinateSpace: coordinateSpace) { sample in
            Value(time: sample.date, location: sample.location, startLocation: sample.startLocation)
        }
    }
}
