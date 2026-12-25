import Foundation
@_spi(Host) import AtomicCore

/// A view that shows the progress of a task over time (`SwiftUI.ProgressView`).
public struct ProgressView<Label: View, CurrentValueLabel: View>: _RemoveGlobalActorIsolation, View {
    private enum Source {
        case value(Double?, total: Double)
        case timer(ClosedRange<Date>, countsDown: Bool)
        case progress(Progress)
        case configuration(ProgressViewStyleConfiguration)
    }

    @Environment(\.progressViewStyle) private var progressViewStyle: any ProgressViewStyle
    private let source: Source
    private let label: Label?
    private let currentValueLabel: CurrentValueLabel?

    private init(_ source: Source, _ label: Label?, _ currentValueLabel: CurrentValueLabel?) {
        self.source = source
        self.label = label
        self.currentValueLabel = currentValueLabel
    }

    private static func amount<V: BinaryFloatingPoint>(_ value: V?, _ total: V) -> Source {
        .value(value.map { Double($0) }, total: max(Double(total), 0.0001))
    }

    public init<V: BinaryFloatingPoint>(
        value: V?, total: V = 1.0, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(Self.amount(value, total), label(), currentValueLabel())
    }

    /// The part of an interval that has gone by, or that is left (`SwiftUI.ProgressView.init(timerInterval:…)`).
    public init(
        timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(.timer(timerInterval, countsDown: countsDown), label(), currentValueLabel())
    }

    public var value: Double? {
        if case let .value(value, _) = source { return value }
        return fractionCompleted
    }

    public var total: Double {
        if case let .value(_, total) = source { return total }
        return 1
    }

    public var fractionCompleted: Double? { fraction(at: Date()) }

    private func fraction(at date: Date) -> Double? {
        switch source {
        case let .value(value, total): return value.map { min(max($0 / total, 0.0), 1.0) }
        case let .timer(interval, countsDown):
            let length = interval.upperBound.timeIntervalSince(interval.lowerBound)
            let gone = length > 0 ? min(max(date.timeIntervalSince(interval.lowerBound) / length, 0), 1) : 1
            return countsDown ? 1 - gone : gone
        case .progress(let progress): return progress.isIndeterminate ? nil : progress.fractionCompleted
        case .configuration(let configuration): return configuration.fractionCompleted
        }
    }

    public var body: some View {
        switch source {
        case .value: return AnyView(bar(fractionCompleted))
        case let .timer(interval, _):
            // It moves about a point at a time, and rests once the interval is over.
            let length = interval.upperBound.timeIntervalSince(interval.lowerBound)
            let schedule = _TimerSchedule(interval: interval, step: max(1.0 / 30, length / 200))
            return AnyView(TimelineView(schedule) { context in bar(fraction(at: context.date)) })
        case .progress(let progress): return AnyView(_ObservedProgress(progress: progress))
        case .configuration(let configuration):
            var configuration = configuration
            let used = configuration.styleInUse
            configuration.styleInUse = nil
            return Self.styled(progressViewStyle, configuration, used: used)
        }
    }

    private func bar(_ fraction: Double?) -> AnyView {
        Self.styled(progressViewStyle, ProgressViewStyleConfiguration(
            fractionCompleted: fraction,
            label: Label.self == EmptyView.self ? nil : label.map { ProgressViewStyleConfiguration.Label($0) },
            currentValueLabel: CurrentValueLabel.self == EmptyView.self ? nil
                : currentValueLabel.map { ProgressViewStyleConfiguration.CurrentValueLabel($0) }), used: nil)
    }

    /// A style that shows a progress view of its own gets the default one inside.
    private static func styled(_ style: any ProgressViewStyle, _ configuration: ProgressViewStyleConfiguration,
                               used: Any.Type?) -> AnyView {
        func open<S: ProgressViewStyle>(_ style: S) -> AnyView {
            var configuration = configuration
            configuration.styleInUse = S.self
            return AnyView(onMain({ $0.0.makeBody(configuration: $0.1) }, (style, configuration)))
        }
        guard used == nil else {
            return used == type(of: style) ? open(DefaultProgressViewStyle()) : _openExistential(style, do: open)
        }
        let fraction = configuration.fractionCompleted
        return AnyView(_openExistential(style, do: open)._accessibility(fraction == nil ? .busy : .progress, children: .combined) {
            $0.number = fraction ?? 0
            $0.range = fraction == nil ? nil : 0...1
        })
    }
}

/// The dates at which the progress of an interval is shown.
private struct _TimerSchedule: TimelineSchedule {
    let interval: ClosedRange<Date>
    let step: Double

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        let end = interval.upperBound
        let dates = sequence(first: max(startDate, interval.lowerBound)) { date in
            date >= end ? nil : min(end, date.addingTimeInterval(step))
        }
        // A timeline does not show the last date, so the end is there twice.
        return AnySequence([AnySequence(dates), AnySequence([end])].joined())
    }
}

/// The progress of a `Progress`, followed while it is on screen.
#if canImport(Darwin)
private struct _ObservedProgress: _RemoveGlobalActorIsolation, View {
    let progress: Progress
    @State private var fraction: Double?
    @State private var observation: NSKeyValueObservation?

    var body: some View {
        ProgressView(value: progress.isIndeterminate ? nil : fraction ?? progress.fractionCompleted, total: 1.0) {
            Text(progress.localizedDescription ?? "")
        } currentValueLabel: {
            Text(progress.localizedAdditionalDescription ?? "")
        }
        .onAppear {
            let state = $fraction
            observation = progress.observe(\.fractionCompleted) { progress, _ in
                let completed = progress.fractionCompleted
                DispatchQueue.main.async { MainActor.assumeIsolated { state.wrappedValue = completed } }
            }
        }
        .onDisappear { observation = nil }
    }
}
#else
private struct _ObservedProgress: _RemoveGlobalActorIsolation, View {
    let progress: Progress

    // Without key-value observing it is looked at again and again.
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 0.1)) { _ in
            ProgressView(value: progress.isIndeterminate ? nil : progress.fractionCompleted, total: 1.0) {
                Text(progress.localizedDescription ?? "")
            } currentValueLabel: {
                Text(progress.localizedAdditionalDescription ?? "")
            }
        }
    }
}
#endif

extension ProgressView where CurrentValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(value: V?, total: V = 1.0, @ViewBuilder label: () -> Label) {
        self.init(Self.amount(value, total), label(), nil)
    }

    public init(@ViewBuilder label: () -> Label) {
        self.init(.value(nil, total: 1), label(), nil)
    }

    public init() where Label == EmptyView {
        self.init(.value(nil, total: 1), nil, nil)
    }

    public init<V: BinaryFloatingPoint>(value: V?, total: V = 1.0) where Label == EmptyView {
        self.init(Self.amount(value, total), nil, nil)
    }

    public init(_ progress: Progress) where Label == EmptyView {
        self.init(.progress(progress), nil, nil)
    }

    public init(_ titleKey: LocalizedStringKey) where Label == Text {
        self.init(.value(nil, total: 1), Text(titleKey), nil)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S) where Label == Text {
        self.init(.value(nil, total: 1), Text(title), nil)
    }

    public init<V: BinaryFloatingPoint>(_ titleKey: LocalizedStringKey, value: V?, total: V = 1.0) where Label == Text {
        self.init(Self.amount(value, total), Text(titleKey), nil)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V: BinaryFloatingPoint>(_ title: S, value: V?, total: V = 1.0) where Label == Text {
        self.init(Self.amount(value, total), Text(title), nil)
    }
}

extension ProgressView where CurrentValueLabel == DefaultDateProgressLabel {
    public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label) {
        self.init(.timer(timerInterval, countsDown: countsDown), label(),
                  DefaultDateProgressLabel(timerInterval: timerInterval, countsDown: countsDown))
    }

    public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true) where Label == EmptyView {
        self.init(.timer(timerInterval, countsDown: countsDown), nil,
                  DefaultDateProgressLabel(timerInterval: timerInterval, countsDown: countsDown))
    }
}

extension ProgressView where Label == ProgressViewStyleConfiguration.Label,
                             CurrentValueLabel == ProgressViewStyleConfiguration.CurrentValueLabel {
    /// The progress view a style is given, to draw it with something around (`SwiftUI.ProgressView.init(_:)`).
    public init(_ configuration: ProgressViewStyleConfiguration) {
        self.init(.configuration(configuration), nil, nil)
    }
}
