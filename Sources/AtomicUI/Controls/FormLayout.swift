@_spi(Host) import AtomicCore
import struct AtomicGraphics.CGFloat

/// How the form around a control arranges its label.
enum _FormLayout {
    /// Outside a form, the label is right before the control.
    case none
    /// The labels end at a line that all the rows share, and the controls start after it.
    case columns
    /// The label is at the start of the row and the control at its end.
    case grouped
}

private struct FormLayoutKey: EnvironmentKey {
    static let defaultValue = _FormLayout.none
}

private struct InSidebarKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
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
struct _LabeledControl<Label: View, Control: View>: View {
    var spacing = 8.0
    let label: Label
    let control: Control
    @Environment(\._formLayout) private var form
    @Environment(\.labelsHidden) private var labelsHidden

    init(_ label: Label, spacing: Double = 8, @ViewBuilder control: () -> Control) {
        self.label = label
        self.spacing = spacing
        self.control = control()
    }

    var body: some View {
        switch form {
        case .none:
            HStack(spacing: labelsHidden ? 0 : spacing) {
                _HideableLabel(label)
                control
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
            _GroupedRowLayout(hasLabel: !labelsHidden) {
                if !labelsHidden { _ControlLabel(label) }
                // What is inside is not a row of the form.
                control.environment(\._formLayout, .none)
            }
        }
    }
}

/// The label of a control: a title and, under it, what else it has in smaller and fainter text.
struct _ControlLabel<Label: View>: View {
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
    let hasLabel: Bool

    private struct Arrangement {
        var label = LayoutRect(size: LayoutSize(width: 0, height: 0))
        var control = LayoutRect(size: LayoutSize(width: 0, height: 0))
        var labelProposal = ProposedLayoutSize.unspecified
        var controlProposal = ProposedLayoutSize.unspecified
        var size: LayoutSize {
            LayoutSize(width: max(label.maxX, control.maxX), height: max(label.maxY, control.maxY))
        }
    }

    private func arrange(_ width: Double?, _ subviews: LayoutSubviews) -> Arrangement {
        var result = Arrangement()
        guard let last = subviews.last else { return result }
        let ideal = last.sizeThatFits(.unspecified).width
        guard hasLabel, subviews.count > 1 else {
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
            result.label = LayoutRect(size: above)
            result.control = LayoutRect(x: total - below.width, y: above.height + 4, width: below.width, height: below.height)
            return result
        }
        // A control that grows takes a little more than half of the row.
        result.controlProposal = ProposedLayoutSize(width: width == nil ? nil : max(ideal, total * 0.55), height: nil)
        let control = last.dimensions(in: result.controlProposal)
        result.labelProposal = ProposedLayoutSize(width: max(0, total - Double(control.width) - 8), height: nil)
        let title = label.dimensions(in: result.labelProposal)
        // A title with no text, such as a shape, starts where its control does.
        let controlLine = Double(control[.firstTextBaseline])
        let titleLine = Double(title[explicit: .firstTextBaseline] ?? CGFloat(controlLine))
        let line = max(titleLine, controlLine)
        result.label = LayoutRect(x: 0, y: line - titleLine, width: title.width, height: title.height)
        result.control = LayoutRect(x: total - control.width, y: line - controlLine,
                                    width: control.width, height: control.height)
        return result
    }

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        let size = arrange(proposal.width, subviews).size
        return LayoutSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        let result = arrange(bounds.width, subviews)
        if hasLabel, subviews.count > 1 {
            subviews[0].place(at: LayoutPoint(x: bounds.origin.x + result.label.origin.x, y: bounds.origin.y + result.label.origin.y),
                              proposal: result.labelProposal)
        }
        subviews.last?.place(at: LayoutPoint(x: bounds.origin.x + result.control.origin.x,
                                             y: bounds.origin.y + result.control.origin.y), proposal: result.controlProposal)
    }
}

/// The small box with an arrow that a menu has at the end of a row of a grouped form.
struct _MenuArrow: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 9, weight: .bold))
            .frame(width: 16, height: 16)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.08)))
            .padding(.trailing, 2)
    }
}

extension View {
    /// Says where the text that a control has beside it goes: `top` points below the top of the control.
    func _controlBaseline(_ top: Double) -> some View {
        alignmentGuide(.firstTextBaseline) { _ in CGFloat(top + 13) }
    }
}
