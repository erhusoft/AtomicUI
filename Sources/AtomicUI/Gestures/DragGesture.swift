import Foundation
import struct AtomicGraphics.CGPoint
import struct AtomicGraphics.CGSize
@_spi(Host) import AtomicCore

/// A dragging motion that invokes an action as a drag-based gesture recognizes.
public struct DragGesture: _GestureRecognitionProviding {
    /// The value of a drag gesture.
    public struct Value: Equatable, Sendable {
        /// The time associated with the current drag event.
        public var time: Date

        private var graphicsLocation: AtomicGraphics.CGPoint
        private var graphicsStartLocation: AtomicGraphics.CGPoint
        private var graphicsVelocity = LayoutSize.zero

        /// The location of the current drag event.
        public var location: AtomicGraphics.CGPoint.PlatformValue {
            get { graphicsLocation.platformValue }
            set { graphicsLocation = .init(platformValue: newValue) }
        }

        /// The location of the first drag event.
        public var startLocation: AtomicGraphics.CGPoint.PlatformValue {
            get { graphicsStartLocation.platformValue }
            set { graphicsStartLocation = .init(platformValue: newValue) }
        }

        /// The total translation from the start of the drag gesture to the current event.
        public var translation: AtomicGraphics.CGSize.PlatformValue {
            graphicsLocation.translation(from: graphicsStartLocation).platformValue
        }

        /// A predicted end location for the drag gesture in points.
        public var predictedEndLocation: AtomicGraphics.CGPoint.PlatformValue {
            predictedEnd.platformValue
        }

        /// A predicted end translation for the drag gesture in points.
        public var predictedEndTranslation: AtomicGraphics.CGSize.PlatformValue {
            predictedEnd.translation(from: graphicsStartLocation).platformValue
        }

        /// How much the pointer moves in a second.
        public var velocity: AtomicGraphics.CGSize.PlatformValue {
            AtomicGraphics.CGSize(width: graphicsVelocity.width, height: graphicsVelocity.height).platformValue
        }

        /// Where it would be in a quarter of a second.
        private var predictedEnd: AtomicGraphics.CGPoint {
            AtomicGraphics.CGPoint(x: graphicsLocation.x + graphicsVelocity.width / 4,
                                   y: graphicsLocation.y + graphicsVelocity.height / 4)
        }

        public init(
            time: Date = Date(),
            location: AtomicGraphics.CGPoint.PlatformValue = .zero,
            startLocation: AtomicGraphics.CGPoint.PlatformValue = .zero
        ) {
            self.time = time
            graphicsLocation = .init(platformValue: location)
            graphicsStartLocation = .init(platformValue: startLocation)
        }

        public init(
            time: Date = Date(),
            location: LayoutPoint,
            startLocation: LayoutPoint,
            velocity: LayoutSize = .zero
        ) {
            self.time = time
            graphicsVelocity = velocity
            graphicsLocation = location.graphicsPoint
            graphicsStartLocation = startLocation.graphicsPoint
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
            Value(time: sample.date, location: sample.location, startLocation: sample.startLocation, velocity: sample.velocity)
        }
    }
}
