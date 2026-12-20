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
        let value = _value, bounds = bounds, step = step
        HStack(spacing: labelsHidden ? 0 : 8) {
            _HideableLabel(label)
            _InteractiveStepper { direction in
                let (next, overflow) = direction > 0
                    ? value.wrappedValue.addingReportingOverflow(step)
                    : value.wrappedValue.subtractingReportingOverflow(step)
                if !overflow, bounds.contains(next) { value.wrappedValue = next }
            }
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
struct _InteractiveStepper: View {
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var scheme
    @State private var pressed: Int?
    let step: (Int) -> Void

    var body: some View {
        let size = controlSize.stepperSize
        let renderingSize = controlSize == .large || controlSize == .extraLarge ? .regular : controlSize.renderSize
        _NativeControlBezel(RenderControl(.stepper, size: renderingSize, isPressed: pressed != nil))
            .frame(width: size.width, height: size.height)
            .overlay(VStack(spacing: 0) {
                arrow(1)
                arrow(-1)
            })
    }

    private func arrow(_ direction: Int) -> some View {
        Color(white: scheme == .dark ? 1 : 0, opacity: pressed == direction ? 0.14 : 0)
            ._onPress(pressing: { inside in pressed = inside ? direction : nil }) { step(direction) }
            ._controlHoverHighlight()
    }
}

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
