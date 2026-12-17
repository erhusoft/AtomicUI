import AtomicCore

/// A control for selecting a value from a bounded linear range of values (`SwiftUI.Slider`).
public struct Slider<Label: View>: View {
    @Binding private var value: Double
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let label: Label

    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0.0...1.0,
        step: Double? = nil,
        @ViewBuilder label: () -> Label
    ) {
        self._value = value
        self.bounds = bounds
        self.step = step
        self.label = label()
    }

    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0.0...1.0,
        step: Double? = nil
    ) where Label == EmptyView {
        self._value = value
        self.bounds = bounds
        self.step = step
        self.label = EmptyView()
    }

    public var body: some View {
        HStack(spacing: 8) {
            _HideableLabel(label)
            track
        }
    }

    private var track: _SliderTrack {
        let value = _value
        let bounds = bounds
        let step = step
        return _SliderTrack(fraction: fraction) { fraction in
            let pointed = bounds.lowerBound + fraction * (bounds.upperBound - bounds.lowerBound)
            value.wrappedValue = Self.fitted(pointed, to: bounds, step: step)
        }
    }

    /// Where the value is between the bounds, from 0 to 1.
    private var fraction: Double {
        let length = bounds.upperBound - bounds.lowerBound
        return length > 0 ? (value - bounds.lowerBound) / length : 0
    }

    /// Sets the value, clamping to `bounds` and snapping to `step` if provided.
    @MainActor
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
