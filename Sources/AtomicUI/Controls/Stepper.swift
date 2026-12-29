import Foundation
@_spi(Host) import AtomicCore
#if os(macOS) || os(Windows)
import AtomicRender
#endif

/// A control that performs increment and decrement actions (`SwiftUI.Stepper`).
public struct Stepper<Label: View>: _RemoveGlobalActorIsolation, View {
    private let label: Label
    private let onIncrement: (() -> Void)?
    private let onDecrement: (() -> Void)?
    private let onEditingChanged: (Bool) -> Void
    /// The field the value is typed in, for a stepper with a format.
    private var field: AnyView?
    @Environment(\.controlSize) private var controlSize
    @Environment(\._formLayout) private var form

    public init(
        @ViewBuilder label: () -> Label, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.label = label()
        self.onIncrement = onIncrement
        self.onDecrement = onDecrement
        self.onEditingChanged = onEditingChanged
    }

    fileprivate init<V: Strideable>(
        _ value: Binding<V>, _ bounds: ClosedRange<V>?, _ step: V.Stride, _ label: Label,
        _ onEditingChanged: @escaping (Bool) -> Void
    ) {
        func move(_ stride: V.Stride) {
            let old = value.wrappedValue
            // A whole number has nothing past its last one.
            if let whole = old as? any FixedWidthInteger, let stride = stride as? Int, !Self.fits(whole, stride) { return }
            let next = old.advanced(by: stride)
            if let bounds, !bounds.contains(next) { return }
            value.wrappedValue = next
        }
        self.init(label: { label }, onIncrement: { move(step) }, onDecrement: { move(0 - step) },
                  onEditingChanged: onEditingChanged)
    }

    private static func fits<I: FixedWidthInteger>(_ value: I, _ stride: Int) -> Bool {
        guard let amount = I(exactly: stride.magnitude) else { return false }
        return !(stride < 0 ? value.subtractingReportingOverflow(amount) : value.addingReportingOverflow(amount)).overflow
    }

    public init<V: Strideable>(
        value: Binding<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(value, nil, step, label(), onEditingChanged)
    }

    public init<V: Strideable>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(value, bounds, step, label(), onEditingChanged)
    }

    /// A stepper with a field to type the value in (`SwiftUI.Stepper.init(value:step:format:label:onEditingChanged:)`).
    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value, nil, step, label(), onEditingChanged)
        field = Self.field(value, format)
    }

    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput>, in bounds: ClosedRange<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        @ViewBuilder label: () -> Label, onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value, bounds, step, label(), onEditingChanged)
        field = Self.field(Binding(get: { value.wrappedValue }, set: {
            value.wrappedValue = min(max($0, bounds.lowerBound), bounds.upperBound)
        }), format)
    }

    private static func field<F: ParseableFormatStyle>(_ value: Binding<F.FormatInput>, _ format: F) -> AnyView
    where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        AnyView(TextField(value: value, format: format) { EmptyView() }.frame(width: 50))
    }

    @Environment(\._isInMenu) private var isInMenu

    public var body: some View {
        if isInMenu {
            _Submenu {
                Button("Decrement") { decrement() }
                Button("Increment") { increment() }
            } label: { label }
        } else {
            stepper
        }
    }

    private var stepper: some View {
        // The label is followed by the pair of arrows, and the stepper takes no more room.
        // On the line of the text of the field.
        _LabeledControl(label._bodyLabel().padding(.bottom, field == nil ? 0 : 1)) {
            HStack(spacing: field == nil ? 2 : 3) {
                if let field { field }
                #if os(macOS) || os(Windows)
                _InteractiveStepper(step: { $0 > 0 ? increment() : decrement() }, onEditingChanged: onEditingChanged)
                    .controlSize(form == .grouped && controlSize != .mini ? .small : controlSize)
                    ._controlBaseline(form == .grouped ? 13 : _ControlBaseline.stepper[controlSize])
                    ._accessibility(.stepper, children: .replaced) {
                        $0.adjust = { $0 ? increment() : decrement() }
                    }
                #else
                Button("-") { decrement() }
                Button("+") { increment() }
                #endif
            }
        }
        ._standardSpacing()
    }

    /// Does what the upper arrow does.
    public func increment() { onIncrement?() }

    /// Does what the lower arrow does.
    public func decrement() { onDecrement?() }
}

extension Stepper where Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(label: { Text(titleKey) }, onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(label: { Text(title) }, onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged)
    }

    public init<V: Strideable>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, label: { Text(titleKey) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<V: Strideable, S: StringProtocol>(
        _ title: S, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, label: { Text(title) }, onEditingChanged: onEditingChanged)
    }

    public init<V: Strideable>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: bounds, step: step, label: { Text(titleKey) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<V: Strideable, S: StringProtocol>(
        _ title: S, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: bounds, step: step, label: { Text(title) }, onEditingChanged: onEditingChanged)
    }

    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, format: format, label: { Text(titleKey) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<F: ParseableFormatStyle, S: StringProtocol>(
        _ title: S, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, format: format, label: { Text(title) }, onEditingChanged: onEditingChanged)
    }

    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey, value: Binding<F.FormatInput>, in bounds: ClosedRange<F.FormatInput>,
        step: F.FormatInput.Stride = 1, format: F, onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, in: bounds, step: step, format: format, label: { Text(titleKey) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<F: ParseableFormatStyle, S: StringProtocol>(
        _ title: S, value: Binding<F.FormatInput>, in bounds: ClosedRange<F.FormatInput>,
        step: F.FormatInput.Stride = 1, format: F, onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, in: bounds, step: step, format: format, label: { Text(title) }, onEditingChanged: onEditingChanged)
    }
}

#if os(macOS) || os(Windows)
struct _InteractiveStepper: _RemoveGlobalActorIsolation, View {
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var scheme
    @State private var pressed: Int?
    let step: (Int) -> Void
    var onEditingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        let size = controlSize.stepperSize
        let renderingSize = controlSize == .large || controlSize == .extraLarge ? .regular : controlSize.renderSize
        // The renderer never lets NSStepperCell highlight the lower arrow; the pressed half is shaded in the overlay.
        _NativeControlBezel(RenderControl(.stepper, size: renderingSize, isPressed: pressed != nil))
            .frame(width: size.width, height: size.height)
            .overlay(VStack(spacing: 0) {
                arrow(1)
                arrow(-1)
            }.clipShape(RoundedRectangle(cornerRadius: 4)))
    }

    private func arrow(_ direction: Int) -> some View {
        Color(white: scheme == .dark ? 1 : 0, opacity: pressed == direction ? 0.14 : 0)
            ._onPress(pressing: { inside in
                if inside, pressed == nil { onEditingChanged(true) }
                if !inside, pressed != nil { onEditingChanged(false) }
                pressed = inside ? direction : nil
            }) { step(direction) }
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
