import Testing
import Foundation
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class DateLog: @unchecked Sendable {
    var dates: [Date] = []
}

@MainActor
private func texts(_ hosting: NSHostingView<some View>) -> [String] {
    guard let output = hosting.currentDisplayListOutput,
          let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items.compactMap {
        if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { return string } else { return nil }
    }
}

@Suite(.serialized) @MainActor
 struct TimelineViewUpdateTests {
    @Test func aPeriodicScheduleStartsAtItsLastDateBeforeTheStart() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let schedule = PeriodicTimelineSchedule(from: start, by: 10)
        let entries = Array(schedule.entries(from: start.addingTimeInterval(25), mode: .normal).prefix(3))
        #expect(entries == [1020, 1030, 1040].map { Date(timeIntervalSinceReferenceDate: $0) })
    }

    @Test func anAnimationScheduleIsATimelineSchedule() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let entries = Array(AnimationTimelineSchedule(minimumInterval: 0.5).entries(from: start, mode: .normal).prefix(3))
        #expect(entries == [0, 0.5, 1].map { Date(timeIntervalSinceReferenceDate: $0) })
        let paused = Array(AnimationTimelineSchedule(paused: true).entries(from: start, mode: .normal).prefix(3))
        #expect(paused.count == 1)
    }

    /// Nothing asks for a redraw here: the view has to change by itself as time passes.
    @MainActor
    @Test(.timeLimit(.minutes(1))) func theContentIsRebuiltAtEachEntry() async throws {
        let log = DateLog()
        let hosting = NSHostingView(rootView: TimelineView(.periodic(from: Date(), by: 0.05)) { context in
            let _ = log.dates.append(context.date)
            Text("tick \(log.dates.count)")
        })
        hosting.layout()
        let first = texts(hosting)
        #expect(first.count == 1)
        while log.dates.count < 4 {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(texts(hosting) != first)
        #expect(zip(log.dates, log.dates.dropFirst()).allSatisfy { $0 < $1 })
    }

    @MainActor
    @Test func theCadenceFollowsTheSchedule() {
        var cadences: [TimelineView<PeriodicTimelineSchedule, Text>.Context.Cadence] = []
        for interval in [0.5, 120.0] {
            let hosting = NSHostingView(rootView: TimelineView(.periodic(from: Date(), by: interval)) { context in
                let _ = cadences.append(context.cadence)
                Text("x")
            })
            hosting.layout()
        }
        #expect(cadences.first == .seconds)
        #expect(cadences.last == .minutes)
    }
}
