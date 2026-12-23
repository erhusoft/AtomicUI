import Foundation
import struct AtomicGraphics.CGPoint
@_spi(Host) import AtomicCore

/// Two fingers that come together or apart on a trackpad (`SwiftUI.MagnifyGesture`).
public struct MagnifyGesture: _GestureRecognitionProviding {
    public typealias Body = Never

    public struct Value: Equatable, Sendable {
        public var time: Date
        /// How many times larger it is than when it began.
        public var magnification: Double
        /// How much the magnification changes in a second.
        public var velocity: Double
        /// Where it began, as a part of the size of the view.
        public var startAnchor: UnitPoint
        private var start: LayoutPoint

        /// Where it began in the view.
        public var startLocation: AtomicGraphics.CGPoint.PlatformValue {
            get { start.graphicsPoint.platformValue }
            set { let point = AtomicGraphics.CGPoint(platformValue: newValue); start = LayoutPoint(x: point.x, y: point.y) }
        }

        init(_ sample: _TrackpadSample) {
            time = sample.date
            magnification = sample.value
            velocity = sample.velocity
            startAnchor = sample.startAnchor
            start = sample.startLocation
        }
    }

    public var minimumScaleDelta: Double

    public init(minimumScaleDelta: Double = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .trackpad(.magnification, minimumDelta: minimumScaleDelta, value: Value.init)
    }
}

/// Two fingers that turn on a trackpad (`SwiftUI.RotateGesture`).
public struct RotateGesture: _GestureRecognitionProviding {
    public typealias Body = Never

    public struct Value: Equatable, Sendable {
        public var time: Date
        /// How much it has turned since it began.
        public var rotation: Angle
        /// How much it turns in a second.
        public var velocity: Angle
        /// Where it began, as a part of the size of the view.
        public var startAnchor: UnitPoint
        private var start: LayoutPoint

        /// Where it began in the view.
        public var startLocation: AtomicGraphics.CGPoint.PlatformValue {
            get { start.graphicsPoint.platformValue }
            set { let point = AtomicGraphics.CGPoint(platformValue: newValue); start = LayoutPoint(x: point.x, y: point.y) }
        }

        init(_ sample: _TrackpadSample) {
            time = sample.date
            rotation = .degrees(sample.value)
            velocity = .degrees(sample.velocity)
            startAnchor = sample.startAnchor
            start = sample.startLocation
        }
    }

    public var minimumAngleDelta: Angle

    public init(minimumAngleDelta: Angle = .degrees(1)) {
        self.minimumAngleDelta = minimumAngleDelta
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .trackpad(.rotation, minimumDelta: abs(minimumAngleDelta.degrees), value: Value.init)
    }
}

/// A `MagnifyGesture` that only gives the magnification (`SwiftUI.MagnificationGesture`).
public struct MagnificationGesture: _GestureRecognitionProviding {
    public typealias Value = Double
    public typealias Body = Never

    public var minimumScaleDelta: Double

    public init(minimumScaleDelta: Double = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .trackpad(.magnification, minimumDelta: minimumScaleDelta) { $0.value }
    }
}

/// A `RotateGesture` that only gives the angle (`SwiftUI.RotationGesture`).
public struct RotationGesture: _GestureRecognitionProviding {
    public typealias Value = Angle
    public typealias Body = Never

    public var minimumAngleDelta: Angle

    public init(minimumAngleDelta: Angle = .degrees(1)) {
        self.minimumAngleDelta = minimumAngleDelta
    }

    public var _gestureRecognition: _GestureRecognition<Value>? {
        .trackpad(.rotation, minimumDelta: abs(minimumAngleDelta.degrees)) { .degrees($0.value) }
    }
}
