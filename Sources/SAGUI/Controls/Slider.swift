import SAGCore

/// A control for selecting a value from a bounded linear range of values (`SwiftUI.Slider`).
public struct Slider<Label: View>: View {
    public typealias Body = HStack<TupleView<(Label, Rectangle)>>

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

    public var body: HStack<TupleView<(Label, Rectangle)>> {
        HStack {
            label
            Rectangle()
        }
    }

    /// Sets the value, clamping to `bounds` and snapping to `step` if provided.
    @MainActor
    public func updateValue(_ newValue: Double) {
        let clamped = min(max(newValue, bounds.lowerBound), bounds.upperBound)
        if let step = step, step > 0 {
            let steps = ((clamped - bounds.lowerBound) / step).rounded()
            value = bounds.lowerBound + steps * step
        } else {
            value = clamped
        }
    }
}
