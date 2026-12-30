#if canImport(AppKit)
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@MainActor @Suite(.serialized) struct TrackpadGestureTests {
    private let center = LayoutPoint(x: 80, y: 40)

    private func checkMagnification<G: Gesture>(_ gesture: G) throws where G.Value == Double {
        var changes: [Double] = []
        var ends: [Double] = []
        let screen = Screen(Color.red.gesture(AnyGesture(gesture
            .onChanged { changes.append($0) }
            .onEnded { ends.append($0) })), width: 160, height: 80)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(trackpad: .magnification, at: center, delta: 0, phase: .began))
        #expect(host.send(trackpad: .magnification, at: center, delta: 0.01, phase: .changed))
        #expect(changes.isEmpty)
        let outside = LayoutPoint(x: 200, y: 100)
        #expect(host.send(trackpad: .magnification, at: outside, delta: 0.20, phase: .changed))
        #expect(host.send(trackpad: .magnification, at: outside, delta: 0, phase: .ended))
        #expect(changes.count == 1)
        #expect(ends == changes)
        #expect(abs((try #require(ends.first)) - 1.212) < 0.0001)
    }

    private func checkRotation<G: Gesture>(_ gesture: G) throws where G.Value == Angle {
        var changes: [Angle] = []
        var ends: [Angle] = []
        let screen = Screen(Color.red.gesture(gesture
            .onChanged { changes.append($0) }
            .onEnded { ends.append($0) }), width: 160, height: 80)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(trackpad: .rotation, at: center, delta: 0, phase: .began))
        #expect(host.send(trackpad: .rotation, at: center, delta: -2, phase: .changed))
        #expect(changes.isEmpty)
        #expect(host.send(trackpad: .rotation, at: center, delta: -8, phase: .changed))
        #expect(host.send(trackpad: .rotation, at: center, delta: 0, phase: .ended))
        #expect(changes == [.degrees(-10)])
        #expect(ends == changes)
    }

    @Test func modernAndLegacyMagnificationRecognizeTheSameSequence() throws {
        try checkMagnification(MagnifyGesture(minimumScaleDelta: 0.10).map(\.magnification))
        try checkMagnification(MagnificationGesture(minimumScaleDelta: 0.10))
    }

    @Test func modernAndLegacyRotationRecognizeTheSameSequence() throws {
        try checkRotation(RotateGesture(minimumAngleDelta: .degrees(5)).map(\.rotation))
        try checkRotation(RotationGesture(minimumAngleDelta: .degrees(5)))
    }

    @Test func barrierBlocksGesturesAndCancellationDoesNotEndThem() throws {
        var changes = 0
        var ends = 0
        let gesture = RotateGesture().onChanged { _ in changes += 1 }.onEnded { _ in ends += 1 }
        let covered = Screen(ZStack {
            Color.red.gesture(gesture)
            Color.clear._barrier {}
        }, width: 160, height: 80)
        let coveredHost = try #require(covered.hosting.graphHost)
        #expect(!coveredHost.send(trackpad: .rotation, at: center, delta: 10, phase: .began))
        #expect(changes == 0)

        let screen = Screen(Color.red.gesture(gesture), width: 160, height: 80)
        let host = try #require(screen.hosting.graphHost)
        #expect(host.send(trackpad: .rotation, at: center, delta: 10, phase: .began))
        #expect(host.send(trackpad: .rotation, at: center, delta: 0, phase: .cancelled))
        #expect(!host.send(trackpad: .rotation, at: center, delta: 0, phase: .ended))
        #expect(changes == 1)
        #expect(ends == 0)
    }
}
#endif
