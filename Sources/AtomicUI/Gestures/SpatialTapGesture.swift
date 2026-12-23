import struct AtomicGraphics.CGPoint
@_spi(Host) import AtomicCore

/// Taps that know where they are (`SwiftUI.SpatialTapGesture`).
public struct SpatialTapGesture: _GestureRecognitionProviding {
    public typealias Body = Never

    public struct Value: Equatable, Sendable {
        private var point: LayoutPoint

        public var location: AtomicGraphics.CGPoint.PlatformValue {
            get { point.graphicsPoint.platformValue }
            set { let new = AtomicGraphics.CGPoint(platformValue: newValue); point = LayoutPoint(x: new.x, y: new.y) }
        }

        init(_ sample: _SpatialPointerSample) { point = sample.location }
    }

    public var count: Int
    public var coordinateSpace: CoordinateSpace

    public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) {
        self.count = count
        self.coordinateSpace = coordinateSpace
    }

    public init(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol) {
        self.init(count: count, coordinateSpace: coordinateSpace.coordinateSpace)
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .spatialTap(count: count, coordinateSpace: coordinateSpace, value: Value.init)
    }
}
