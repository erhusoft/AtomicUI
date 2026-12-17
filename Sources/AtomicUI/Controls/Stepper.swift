import AtomicCore

/// A control that performs increment and decrement actions (`SwiftUI.Stepper`).
public struct Stepper<Label: View>: View {
    public typealias Body = HStack<TupleView<(_HideableLabel<Label>, Spacer, Button<Text>, Button<Text>)>>

    @Binding private var value: Int
    private let bounds: ClosedRange<Int>
    private let step: Int
    private let label: Label

    public init(
        value: Binding<Int>,
        in bounds: ClosedRange<Int> = Int.min...Int.max,
        step: Int = 1,
        @ViewBuilder label: () -> Label
    ) {
        self._value = value
        self.bounds = bounds
        self.step = step
        self.label = label()
    }

    public init(
        _ titleKey: String,
        value: Binding<Int>,
        in bounds: ClosedRange<Int> = Int.min...Int.max,
        step: Int = 1
    ) where Label == Text {
        self._value = value
        self.bounds = bounds
        self.step = step
        self.label = Text(titleKey)
    }

    public var body: HStack<TupleView<(_HideableLabel<Label>, Spacer, Button<Text>, Button<Text>)>> {
        let valBinding = _value
        let b = bounds
        let s = step
        return HStack {
            _HideableLabel(label)
            Spacer()
            Button("-") {
                let prev = valBinding.wrappedValue - s
                if prev >= b.lowerBound {
                    valBinding.wrappedValue = prev
                }
            }
            Button("+") {
                let next = valBinding.wrappedValue + s
                if next <= b.upperBound {
                    valBinding.wrappedValue = next
                }
            }
        }
    }

    /// Increments the value by `step`, clamped to `bounds`.
    @MainActor
    public func increment() {
        let next = value + step
        if next <= bounds.upperBound {
            value = next
        }
    }

    /// Decrements the value by `step`, clamped to `bounds`.
    @MainActor
    public func decrement() {
        let prev = value - step
        if prev >= bounds.lowerBound {
            value = prev
        }
    }
}
