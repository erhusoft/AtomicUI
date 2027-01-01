import Testing
import Foundation
import AtomicGraph
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class DateLog: @unchecked Sendable {
    var dates: [Date] = []
}

extension Double {
    /// Dates are not exact to the last digit.
    fileprivate func rounded(to step: Double) -> Double { (self / step).rounded() / (1 / step) }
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

    @Test func aPeriodicScheduleGoesOnBeforeItsStart() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let entries = PeriodicTimelineSchedule(from: start, by: 5).entries(from: start - 12, mode: .normal).prefix(3)
        #expect(Array(entries) == [990, 995, 1000].map { Date(timeIntervalSinceReferenceDate: $0) })
    }

    @Test func anAnimationScheduleHasNoDatesWhenItIsPaused() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        func entries(_ schedule: AnimationTimelineSchedule, _ mode: TimelineScheduleMode = .normal) -> [Double] {
            schedule.entries(from: start, mode: mode).prefix(3).map(\.timeIntervalSinceReferenceDate)
        }
        #expect(entries(AnimationTimelineSchedule(minimumInterval: 0.5)) == [0, 0.5, 1])
        #expect(abs(entries(.animation)[1] - 1.0 / 120) < 1e-6)
        #expect(entries(AnimationTimelineSchedule(minimumInterval: 0.5, paused: true)).isEmpty)
        #expect(entries(AnimationTimelineSchedule(minimumInterval: 0.5), .lowFrequency).isEmpty)
    }

    /// The dates that are shown at each time, in seconds from the first one.
    private func shown<S: TimelineSchedule>(_ schedule: (Date) -> S, at times: [Double]) -> [Double] {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TimelineClock<S>()
        return times.map { clock.date(of: schedule(start), at: start + $0).timeIntervalSince(start).rounded(to: 0.001) }
    }

    /// What `TimelineView` shows in macOS 15.8.3.
    @Test func theLastDateThatPassedIsShownUnlessItIsTheLastOfAll() {
        #expect(shown({ .explicit([$0 - 30, $0 - 5]) }, at: [0, 1]) == [-30, -30])
        #expect(shown({ .explicit([$0 + 0.7, $0 + 1.1]) }, at: [0, 0.8, 2]) == [0.7, 0.7, 0.7])
        #expect(shown({ .explicit([$0 - 30, $0 - 5, $0 + 0.7, $0 + 1.2]) }, at: [0, 0.8, 2]) == [-5, 0.7, 0.7])
        #expect(shown({ .explicit([$0 - 5, $0 + 100]) }, at: [0, 1]) == [-5, -5])
        #expect(shown({ _ in .explicit([Date]()) }, at: [0.1, 2]) == [0.1, 0.1])
        #expect(shown({ .periodic(from: $0 - 10, by: 60) }, at: [0, 49, 51, 200]) == [-10, -10, 50, 170])
    }

    /// As the last date is not shown, reaching it changes nothing, and the view does not ask to be worked out then.
    @Test func theLastDateIsNotWaitedFor() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TimelineClock<ExplicitTimelineSchedule<[Date]>>()
        let schedule = ExplicitTimelineSchedule([start - 30, start - 5, start + 0.7, start + 1.2])
        _ = clock.date(of: schedule, at: start)
        #expect(clock.nextChange == start + 0.7)
        _ = clock.date(of: schedule, at: start + 0.8)
        #expect(clock.next == start + 1.2)
        #expect(clock.nextChange == nil)
        var future = TimelineClock<ExplicitTimelineSchedule<[Date]>>()
        _ = future.date(of: ExplicitTimelineSchedule([start + 0.7, start + 1.1]), at: start)
        #expect(future.nextChange == nil)
    }

    @Test func pausingKeepsTheDateAndGoingOnStartsFromNow() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TimelineClock<AnimationTimelineSchedule>()
        func shown(paused: Bool, at time: Double) -> Double {
            clock.date(of: .animation(minimumInterval: 0.25, paused: paused), at: start + time).timeIntervalSince(start)
                .rounded(to: 0.001)
        }
        #expect(shown(paused: true, at: 0.1) == 0.1)
        #expect(shown(paused: true, at: 0.5) == 0.1)
        #expect(clock.next == nil)
        #expect(shown(paused: false, at: 1) == 1)
        #expect(shown(paused: false, at: 1.6) == 1.5)
        #expect(shown(paused: true, at: 2) == 1.5)
        #expect(clock.next == nil)
    }

    @Test func datesThatDoNotGoForwardDoNotHang() {
        #expect(shown({ _ in .animation(minimumInterval: 0) }, at: [0, 1]) == [0, 0])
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

    @Test func theCadenceIsAlwaysLive() {
        var cadences: [TimelineViewDefaultContext.Cadence] = []
        for interval in [0.5, 120.0] {
            let hosting = NSHostingView(rootView: TimelineView(.periodic(from: Date(), by: interval)) { context in
                let _ = cadences.append(context.cadence)
                Text("x")
            })
            hosting.layout()
        }
        #expect(Set(cadences) == [.live])
        #expect(TimelineViewDefaultContext.Cadence.live < .seconds && TimelineViewDefaultContext.Cadence.seconds < .minutes)
    }
}
