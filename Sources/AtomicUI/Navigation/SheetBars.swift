import AtomicCore
import AtomicGraph

extension EnvironmentValues {
    /// Whether the views are the ones of a sheet, which has bars of its own.
    @Entry var _isInSheet = false
}

/// The title of the page of a `NavigationStack` in a sheet, over it [O: mini app «navhoja»].
struct _SheetTitleBar: _RemoveGlobalActorIsolation, View {
    let title: String
    let goesBack: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                if goesBack {
                    Button(action: action) {
                        Image(systemName: "chevron.backward")
                            .frame(width: 20, height: 20)
                            .background { RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.3)) }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back")
                }
                Text(title).font(.system(size: 13, weight: .bold)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.leading, goesBack ? 9 : 14)
            .padding(.trailing, 14)
            .frame(height: 37)
            Divider()
        }
    }
}

/// A bar under a content that says how wide both are.
private struct _SheetBarLayout: Layout {
    private func height(of bar: Subviews.SubSequence, width: Double) -> Double {
        bar.reduce(0) { $0 + $1.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> LayoutSize {
        guard let content = subviews.first else { return .zero }
        var size = content.sizeThatFits(proposal)
        let bar = height(of: subviews.dropFirst(), width: size.width)
        if let height = proposal.height {
            size = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: max(0, height - bar)))
        }
        return LayoutSize(width: size.width, height: size.height + bar)
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let bar = height(of: subviews.dropFirst(), width: bounds.width)
        subviews.first?.place(at: LayoutPoint(x: bounds.midX, y: bounds.minY), anchor: .top,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height - bar))
        for view in subviews.dropFirst() {
            view.place(at: LayoutPoint(x: bounds.minX, y: bounds.maxY - bar), anchor: .topLeading,
                       proposal: ProposedViewSize(width: bounds.width, height: bar))
        }
    }
}

/// Shows the items of the toolbar of a sheet in a bar under it: the ones that leave it at the end.
struct _SheetToolbar: _RemoveGlobalActorIsolation, ViewModifier {
    /// An alert has no bar.
    let isSheet: Bool
    @State private var entries: [_ToolbarEntry] = []

    private static func order(_ entry: _ToolbarEntry) -> Int {
        switch entry.placement.role {
        case .cancellationAction: 1
        case .confirmationAction, .primaryAction: 2
        default: 0
        }
    }

    private func items(_ orders: ClosedRange<Int>) -> some View {
        let shown = entries.enumerated()
            .filter { $0.element.spacer == nil && orders.contains(Self.order($0.element)) }
            .sorted { (Self.order($0.element), $0.offset) < (Self.order($1.element), $1.offset) }
        return ForEach(shown, id: \.offset) { $0.element.view }
    }

    @ViewBuilder func body(content: Content) -> some View {
        if isSheet {
            _SheetBarLayout {
                content
                    .onPreferenceChange(ToolbarItemsKey.self) { entries = $0 }
                    .transformPreference(ToolbarItemsKey.self) { $0 = [] }
                if !entries.isEmpty {
                    VStack(spacing: 0) {
                        Divider()
                        HStack(spacing: 8) {
                            items(0...0)
                            Spacer(minLength: 0)
                            items(1...2)
                        }
                        .padding(20)
                    }
                }
            }
        } else {
            content
        }
    }
}

extension _ToolbarEntry: Equatable {
    public static func == (one: Self, other: Self) -> Bool {
        one.id == other.id && one.placement == other.placement && one.column == other.column
            && (one.spacer == nil) == (other.spacer == nil) && haveSameContent(one.view, other.view)
    }
}
