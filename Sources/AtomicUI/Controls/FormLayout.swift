import Foundation
@_spi(Host) import AtomicCore

/// How the form around a control arranges its label.
enum _FormLayout {
    /// Outside a form, the label is right before the control.
    case none
    /// The labels end at a line that all the rows share, and the controls start after it.
    case columns
    /// The label is at the start of the row and the control at its end.
    case grouped
    /// In a row of a list, with the label at its start and the control at its end.
    case listRow
}

private struct FormLayoutKey: EnvironmentKey {
    static let defaultValue = _FormLayout.none
}

private struct InSidebarKey: EnvironmentKey {
    static let defaultValue = false
}

/// How a list arranges and colors the labels of its rows.
struct _ListLabelLook {
    /// The room the icons are centered in, and the room between it and the titles.
    var column: Double
    var gap: Double
    /// The color the row asks for its icon.
    var tint: Color?
    /// Whether the icon takes the tint around it. Other lists always use the accent.
    var takesTint = false
    /// How strong the color of the icon is.
    var opacity = 1.0
}

extension EnvironmentValues {
    /// How the labels look in the row of a list, when the view is in one.
    @Entry var _listLabel: _ListLabelLook?

    var _formLayout: _FormLayout {
        get { self[FormLayoutKey.self] }
        set { self[FormLayoutKey.self] = newValue }
    }

    /// Whether the view is in the column at the side of a split view, which draws the background.
    var _isInSidebar: Bool {
        get { self[InSidebarKey.self] }
        set { self[InSidebarKey.self] = newValue }
    }
}

extension HorizontalAlignment {
    private enum FormControls: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { 0 }
    }

    /// Where the controls of a form in columns start.
    static let _formControls = HorizontalAlignment(FormControls.self)
}

/// A control after its label, arranged as the form around them asks for.
struct _LabeledControl<Label: View, Control: View>: _RemoveGlobalActorIsolation, View {
    let label: Label
    let control: Control
    /// How they are lined up outside a form. Inside, they share the first line of text.
    let alignment: VerticalAlignment
    /// Whether the control goes to the end of the row of a list.
    let fillsRows: Bool
    @Environment(\._formLayout) private var form
    @Environment(\.labelsHidden) private var givesNoLabel
    @Environment(\._isInToolbar) private var isInToolbar
    /// A toolbar has no room for the labels of its controls.
    private var labelsHidden: Bool { givesNoLabel || isInToolbar }

    init(_ label: Label, alignment: VerticalAlignment = .center, fillsRows: Bool = true, @ViewBuilder control: () -> Control) {
        self.label = label
        self.alignment = alignment
        self.fillsRows = fillsRows
        self.control = control()
    }

    var body: some View {
        _AccessibilityPair(label: label, control: control, isLabelHidden: labelsHidden, content: arranged)
    }

    @ViewBuilder private func arranged(_ label: AnyView, _ control: AnyView) -> some View {
        switch form {
        case .none:
            if labelsHidden {
                control
            } else {
                HStack(alignment: alignment, spacing: 8) {
                    label.layoutPriority(1)
                    control
                }
            }
        case .listRow:
            if labelsHidden {
                control
            } else {
                HStack(alignment: .firstTextBaseline, spacing: fillsRows ? 0 : 8) {
                    label.layoutPriority(1)
                    if fillsRows { Spacer(minLength: 8) }
                    control
                }
            }
        case .columns:
            if labelsHidden {
                control
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    _ControlLabel(label)
                        .fixedSize(horizontal: true, vertical: false)
                        .alignmentGuide(._formControls) { $0.width + 8 }
                    control
                }
            }
        case .grouped:
            // What is inside is not a row of the form.
            if labelsHidden {
                control.environment(\._formLayout, .none)
            } else {
                _GroupedRowLayout {
                    _ControlLabel(label)
                    control.environment(\._formLayout, .none)
                }
            }
        }
    }
}

/// The label of a control: a title and, under it, what else it has in smaller and fainter text.
struct _ControlLabel<Label: View>: _RemoveGlobalActorIsolation, View {
    let label: Label

    init(_ label: Label) { self.label = label }

    @ViewBuilder var body: some View {
        if !_viewSplits(Label.self) { label } else { several }
    }

    private var several: some View {
        Group(subviews: label) { parts in
            if parts.count > 1 {
                VStack(alignment: .leading, spacing: 2) {
                    parts[0]
                    ForEach(parts.dropFirst()) {
                        $0.font(.subheadline).foregroundStyle(HierarchicalShapeStyle.secondary)
                    }
                }
            } else {
                parts
            }
        }
    }
}

/// The rows of a form in columns: the widest label sets where all the controls start.
struct _FormColumnsLayout: Layout {
    private func labels(_ subviews: LayoutSubviews) -> [Double] {
        subviews.map { Double($0.dimensions(in: .unspecified)[explicit: ._formControls] ?? 0) }
    }

    private func gaps(_ subviews: LayoutSubviews) -> [Double] {
        zip(subviews, subviews.dropFirst()).map { Double($0.spacing.distance(to: $1.spacing, along: .vertical)) } + [0]
    }

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        let labels = labels(subviews), widest = labels.max() ?? 0
        var size = LayoutSize(width: 0, height: 0)
        for ((view, label), gap) in zip(zip(subviews, labels), gaps(subviews)) {
            let own = view.sizeThatFits(ProposedLayoutSize(width: proposal.width.map { max(0, $0 - widest + label) }, height: nil))
            size.width = max(size.width, own.width + widest - label)
            size.height += own.height + gap
        }
        return size
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        let labels = labels(subviews), widest = labels.max() ?? 0
        var y = bounds.origin.y
        for ((view, label), gap) in zip(zip(subviews, labels), gaps(subviews)) {
            let offered = ProposedLayoutSize(width: max(0, bounds.width - widest + label), height: nil)
            view.place(at: LayoutPoint(x: bounds.origin.x + widest - label, y: y), proposal: offered)
            y += view.sizeThatFits(offered).height + gap
        }
    }
}

/// A row of a grouped form: the label at the start and the control at the end, on the same line of text, or under the
/// label when there is no room beside it.
struct _GroupedRowLayout: Layout {
    private struct Arrangement {
        var label = LayoutRect.zero
        var control = LayoutRect.zero
        var labelProposal = ProposedLayoutSize.unspecified
        var controlProposal = ProposedLayoutSize.unspecified
        var size: LayoutSize {
            LayoutSize(width: max(label.maxX, control.maxX), height: max(label.maxY, control.maxY))
        }
    }

    private func arrange(_ width: CGFloat?, _ subviews: LayoutSubviews) -> Arrangement {
        var result = Arrangement()
        guard let last = subviews.last else { return result }
        let ideal = last.sizeThatFits(.unspecified).width
        guard subviews.count > 1 else {
            result.controlProposal = ProposedLayoutSize(width: width, height: nil)
            let size = last.sizeThatFits(result.controlProposal)
            result.control = LayoutRect(x: max(0, (width ?? size.width) - size.width), y: 0, width: size.width, height: size.height)
            return result
        }
        let label = subviews[0]
        let total = width ?? label.sizeThatFits(.unspecified).width + 8 + ideal
        if width != nil, ideal > total * 0.9 {
            result.labelProposal = ProposedLayoutSize(width: total, height: nil)
            result.controlProposal = ProposedLayoutSize(width: total, height: nil)
            let above = label.sizeThatFits(result.labelProposal), below = last.sizeThatFits(result.controlProposal)
            result.label = LayoutRect(origin: .zero, size: above)
            result.control = LayoutRect(x: total - below.width, y: above.height + 4, width: below.width, height: below.height)
            return result
        }
        // A control that grows takes a little more than half of the row.
        result.controlProposal = ProposedLayoutSize(width: width == nil ? nil : max(ideal, total * 0.55), height: nil)
        let control = last.dimensions(in: result.controlProposal)
        result.labelProposal = ProposedLayoutSize(width: max(0, total - control.width - 8), height: nil)
        let title = label.dimensions(in: result.labelProposal)
        // The label is at the top. The control goes a little into the margin above to share its line of text; one that
        // would go further stays at the top too.
        let controlLine = control[.firstTextBaseline]
        // A label with nothing to read has no line to share.
        let titleLine = title.width > 0 ? title[explicit: .firstTextBaseline] : nil
        let top = (titleLine ?? controlLine) - controlLine
        result.label = LayoutRect(x: 0, y: 0, width: title.width, height: title.height)
        result.control = LayoutRect(x: total - control.width, y: top < -5 ? 0 : top,
                                    width: control.width, height: control.height)
        return result
    }

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        let size = arrange(proposal.width, subviews).size
        return LayoutSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        let result = arrange(bounds.width, subviews)
        if subviews.count > 1 {
            subviews[0].place(at: LayoutPoint(x: bounds.origin.x + result.label.origin.x, y: bounds.origin.y + result.label.origin.y),
                              proposal: result.labelProposal)
        }
        subviews.last?.place(at: LayoutPoint(x: bounds.origin.x + result.control.origin.x,
                                             y: bounds.origin.y + result.control.origin.y), proposal: result.controlProposal)
    }
}

/// The small box with an arrow that a menu has at the end of a row of a grouped form.
struct _MenuArrow: _RemoveGlobalActorIsolation, View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 9, weight: .bold))
            .frame(width: 16, height: 16)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.08)))
            .padding(.trailing, 2)
            .accessibilityHidden(true)
    }
}

/// How far below the top of a control its line of text is, for each size, as AppKit says it.
struct _ControlBaseline {
    let mini, small, regular, large: Double

    static let segmented = _ControlBaseline(mini: 11, small: 13, regular: 15, large: 19)
    static let pushButton = _ControlBaseline(mini: 9, small: 12, regular: 14, large: 18)
    static let menu = _ControlBaseline(mini: 10, small: 12, regular: 14, large: 18)
    static let `switch` = _ControlBaseline(mini: 10, small: 11, regular: 14, large: 14)
    static let slider = _ControlBaseline(mini: 10, small: 12, regular: 14, large: 14)
    static let stepper = _ControlBaseline(mini: 10, small: 12, regular: 15, large: 15)
    static let colorWell = _ControlBaseline(mini: 9, small: 10, regular: 15, large: 17)

    subscript(size: ControlSize) -> Double {
        switch size {
        case .mini: mini
        case .small: small
        case .regular: regular
        case .large, .extraLarge: large
        }
    }
}

nonisolated extension View {
    /// Says where the text that a control has beside it goes: `y` points below the top of the control.
    /// Without a distance, where the control says it is.
    func _controlBaseline(_ y: Double?) -> some View {
        alignmentGuide(.firstTextBaseline) { y.map { CGFloat($0) } ?? $0[.firstTextBaseline] }
    }

    /// Gives the label of a control the usual font of texts at every size of controls.
    func _bodyLabel() -> some View {
        transformEnvironment(\.font) { if $0 == nil { $0 = .body } }
    }
}
