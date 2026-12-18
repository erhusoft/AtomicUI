@_spi(Host) import AtomicCore
#if os(macOS)
import AtomicRender
#endif

/// A control that performs increment and decrement actions (`SwiftUI.Stepper`).
public struct Stepper<Label: View>: View {
    @Binding private var value: Int
    private let bounds: ClosedRange<Int>
    private let step: Int
    private let label: Label
    @Environment(\.controlSize) private var controlSize
    @Environment(\.labelsHidden) private var labelsHidden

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

    public var body: some View {
        #if os(macOS)
        // On the Mac the label is followed by the native pair of arrows, and the stepper takes no more room.
        let size = controlSize.stepperSize
        let value = _value, bounds = bounds, step = step
        HStack(spacing: labelsHidden ? 0 : 8) {
            _HideableLabel(label)
            // There is no large stepper: a large one is the regular one.
            _NativeControlBezel(RenderControl(.stepper, size: controlSize == .large || controlSize == .extraLarge ? .regular : controlSize.renderSize))
                .frame(width: size.width, height: size.height)
                .overlay(VStack(spacing: 0) {
                    // The upper arrow goes up a step, the lower one down, within the bounds.
                    Color.clear._onPress {
                        if value.wrappedValue <= bounds.upperBound - step { value.wrappedValue += step }
                    }
                    Color.clear._onPress {
                        if value.wrappedValue >= bounds.lowerBound + step { value.wrappedValue -= step }
                    }
                })
        }
        #else
        portableBody
        #endif
    }

    private var portableBody: some View {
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

#if os(macOS)
extension ControlSize {
    /// The size of a stepper's pair of arrows, as on the Mac. Its label keeps the body font at every size.
    var stepperSize: (width: Double, height: Double) {
        switch self {
        case .mini: (9, 13)
        case .small: (11, 16)
        case .regular, .large, .extraLarge: (13, 20)
        }
    }
}
#endif
