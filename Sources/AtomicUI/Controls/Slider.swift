@_spi(Host) import AtomicCore
#if os(macOS) || os(Windows)
import AtomicRender
#endif

/// A control for selecting a value from a bounded linear range of values (`SwiftUI.Slider`).
public struct Slider<Label: View, ValueLabel: View>: _RemoveGlobalActorIsolation, View {
    @Binding private var value: Double
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let label: Label
    private let minimumValueLabel: ValueLabel?
    private let maximumValueLabel: ValueLabel?
    private let onEditingChanged: (Bool) -> Void
    @Environment(\.controlSize) private var controlSize

    fileprivate init<V: BinaryFloatingPoint>(
        _ value: Binding<V>, _ bounds: ClosedRange<V>, _ step: Double?, _ label: Label,
        _ minimum: ValueLabel?, _ maximum: ValueLabel?, _ onEditingChanged: @escaping (Bool) -> Void
    ) {
        _value = value as? Binding<Double> ?? Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = V($0) })
        self.bounds = Double(bounds.lowerBound)...Double(bounds.upperBound)
        self.step = step
        self.label = label
        self.minimumValueLabel = minimum
        self.maximumValueLabel = maximum
        self.onEditingChanged = onEditingChanged
    }

    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        @ViewBuilder minimumValueLabel: () -> ValueLabel, @ViewBuilder maximumValueLabel: () -> ValueLabel,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value, bounds, nil, label(), minimumValueLabel(), maximumValueLabel(), onEditingChanged)
    }

    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        @ViewBuilder minimumValueLabel: () -> ValueLabel, @ViewBuilder maximumValueLabel: () -> ValueLabel,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value, bounds, Double(step), label(), minimumValueLabel(), maximumValueLabel(), onEditingChanged)
    }

    @Environment(\._isInMenu) private var isInMenu

    public var body: some View {
        if isInMenu {
            // A tenth of the way at a time when it has no steps.
            let change = { (sign: Double) in updateValue(value + sign * (step ?? (bounds.upperBound - bounds.lowerBound) / 10)) }
            _Submenu {
                Button("Decrement") { change(-1) }
                Button("Increment") { change(1) }
            } label: { EmptyView() }
        } else {
            slider
        }
    }

    private var slider: some View {
        _LabeledControl(label._bodyLabel()) {
            HStack(spacing: 4) {
                if let minimumValueLabel { Self.small(minimumValueLabel) }
                accessibleTrack._controlBaseline(_ControlBaseline.slider[controlSize])
                if let maximumValueLabel { Self.small(maximumValueLabel) }
            }
        }
        ._standardSpacing()
    }

    /// The labels at the ends are smaller and fainter than the one of the slider, as on the Mac.
    private static func small(_ label: ValueLabel) -> some View {
        label.font(.caption).foregroundStyle(HierarchicalShapeStyle.secondary)
    }

    private var accessibleTrack: some View {
        let value = _value, bounds = bounds, step = step
        return track._accessibility(.slider, children: .replaced) {
            $0.number = value.wrappedValue
            $0.range = bounds
            // Without a step it goes a tenth of the way.
            let amount = step ?? (bounds.upperBound - bounds.lowerBound) / 10
            $0.adjust = { isIncrement in
                value.wrappedValue = Self.fitted(value.wrappedValue + (isIncrement ? amount : -amount), to: bounds, step: step)
            }
        }
    }

    private var track: _SliderTrack {
        let value = _value
        let bounds = bounds
        let step = step
        let change: (Double) -> Void = { fraction in
            let pointed = bounds.lowerBound + fraction * (bounds.upperBound - bounds.lowerBound)
            value.wrappedValue = Self.fitted(pointed, to: bounds, step: step)
        }
        #if os(macOS) || os(Windows)
        let metrics = controlSize.sliderMetrics
        var track = _SliderTrack(fraction: fraction, native: RenderControl(.slider, size: controlSize.renderSize,
                                                                           tickMarks: tickMarks),
                                 height: metrics.height, thumb: metrics.thumb, onChange: change)
        #else
        var track = _SliderTrack(fraction: fraction, onChange: change)
        #endif
        track.onEditingChanged = onEditingChanged
        return track
    }

    /// The tick marks of a slider with a step, one for each value it stops on, as on the Mac.
    private var tickMarks: Int {
        guard let step, step > 0 else { return 0 }
        let count = ((bounds.upperBound - bounds.lowerBound) / step).rounded(.down) + 1
        return count.isFinite && count <= 1000 ? Int(count) : 0
    }

    /// Where the value is between the bounds, from 0 to 1.
    private var fraction: Double {
        let length = bounds.upperBound - bounds.lowerBound
        return length > 0 ? (value - bounds.lowerBound) / length : 0
    }

    /// Sets the value, clamping to `bounds` and snapping to `step` if provided.
    @MainActor @preconcurrency
    public func updateValue(_ newValue: Double) {
        value = Self.fitted(newValue, to: bounds, step: step)
    }

    nonisolated private static func fitted(_ newValue: Double, to bounds: ClosedRange<Double>, step: Double?) -> Double {
        let clamped = min(max(newValue, bounds.lowerBound), bounds.upperBound)
        guard let step, step > 0 else { return clamped }
        let steps = ((clamped - bounds.lowerBound) / step).rounded()
        return min(bounds.lowerBound + steps * step, bounds.upperBound)
    }
}

extension Slider where ValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value, bounds, nil, label(), nil, nil, onEditingChanged)
    }

    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value, bounds, Double(step), label(), nil, nil, onEditingChanged)
    }
}

extension Slider where Label == EmptyView, ValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value, bounds, nil, EmptyView(), nil, nil, onEditingChanged)
    }

    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value, bounds, Double(step), EmptyView(), nil, nil, onEditingChanged)
    }
}

#if os(macOS) || os(Windows)
extension ControlSize {
    /// The height of a slider and the width of its knob, as on the Mac.
    var sliderMetrics: (height: Double, thumb: Double) {
        switch self {
        case .mini: (13, 12)
        case .small: (16, 16)
        case .regular, .large, .extraLarge: (20, 20)
        }
    }
}
#endif
