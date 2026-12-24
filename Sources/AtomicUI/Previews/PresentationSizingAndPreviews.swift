import AtomicCore

// MARK: - PresentationSizing Protocol & Implementations

/// How big a sheet is (`SwiftUI.PresentationSizing`).
public protocol PresentationSizing {
    /// The size the content of the sheet is offered; what it takes of it is the size of the sheet.
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize
}

/// What a sheet shows, to be measured (`SwiftUI.PresentationSizingRoot`).
public struct PresentationSizingRoot {
    let measure: (ProposedViewSize) -> LayoutSize

    init(_ measure: @escaping (ProposedViewSize) -> LayoutSize) { self.measure = measure }

    public func sizeThatFits(_ proposal: ProposedViewSize) -> LayoutSize { measure(proposal) }
}

/// Where a sheet is shown (`SwiftUI.PresentationSizingContext`).
public struct PresentationSizingContext {
    /// The size the sheet has, once it is shown.
    var current: LayoutSize?
}

extension PresentationSizing {
    /// Takes the ideal size of the content along some axes (`SwiftUI.PresentationSizing.fitted(horizontal:vertical:)`).
    public func fitted(horizontal: Bool, vertical: Bool) -> some PresentationSizing {
        _FittingSizing(base: self, horizontal: horizontal, vertical: vertical)
    }

    /// Grows with the content along some axes, but does not shrink (`SwiftUI.PresentationSizing.sticky(horizontal:vertical:)`).
    public func sticky(horizontal: Bool = false, vertical: Bool = false) -> some PresentationSizing {
        _StickySizing(base: self, horizontal: horizontal, vertical: vertical)
    }
}

private struct _FittingSizing<Base: PresentationSizing>: PresentationSizing {
    let base: Base
    let horizontal: Bool, vertical: Bool

    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        var size = base.proposedSize(for: root, context: context)
        if horizontal { size.width = nil }
        if vertical { size.height = nil }
        return size
    }
}

private struct _StickySizing<Base: PresentationSizing>: PresentationSizing {
    let base: Base
    let horizontal: Bool, vertical: Bool

    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        var size = base.proposedSize(for: root, context: context)
        guard let current = context.current else { return size }
        let wanted = root.sizeThatFits(size)
        if horizontal { size.width = max(current.width, wanted.width) }
        if vertical { size.height = max(current.height, wanted.height) }
        return size
    }
}

extension AutomaticPresentationSizing: PresentationSizing {
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 470, height: nil)
    }
}

/// As big as its content wants to be (`SwiftUI.FittedPresentationSizing`).
public struct FittedPresentationSizing: PresentationSizing, Sendable, Equatable {
    public init() {}

    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        .unspecified
    }
}

/// The size of a form (`SwiftUI.FormPresentationSizing`).
public struct FormPresentationSizing: PresentationSizing, Sendable, Equatable {
    public init() {}

    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 470, height: 400)
    }
}

/// The size of a page of text (`SwiftUI.PagePresentationSizing`).
public struct PagePresentationSizing: PresentationSizing, Sendable, Equatable {
    public init() {}

    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 520, height: 560)
    }
}

/// Gives the content of a sheet the size its `sizing` says, never more than there is.
struct _SheetLayout: Layout, @unchecked Sendable {
    let sizing: any PresentationSizing
    var isSheet = true
    /// The room there is for a content that takes any size.
    var limit = LayoutSize(width: Double.infinity, height: Double.infinity)

    final class Cache { var size: LayoutSize? }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> LayoutSize {
        guard let content = subviews.first else { return .zero }
        guard isSheet else { return content.sizeThatFits(proposal) }
        let root = PresentationSizingRoot { content.sizeThatFits($0) }
        let offered = sizing.proposedSize(for: root, context: PresentationSizingContext(current: cache.size))
        var size = content.sizeThatFits(offered)
        if size.width > limit.width || size.height > limit.height {
            size = content.sizeThatFits(ProposedViewSize(width: min(size.width, limit.width), height: min(size.height, limit.height)))
        }
        // The sheets of the Mac are not smaller than this.
        if !(sizing is FittedPresentationSizing) { size = LayoutSize(width: max(size.width, 100), height: max(size.height, 80)) }
        cache.size = size
        return LayoutSize(width: min(size.width, proposal.width ?? .infinity), height: min(size.height, proposal.height ?? .infinity))
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        subviews.first?.place(at: LayoutPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

extension PresentationSizing where Self == AutomaticPresentationSizing {
    public static var automatic: AutomaticPresentationSizing { AutomaticPresentationSizing() }
}

extension PresentationSizing where Self == FittedPresentationSizing {
    public static var fitted: FittedPresentationSizing { FittedPresentationSizing() }
}

extension PresentationSizing where Self == FormPresentationSizing {
    public static var form: FormPresentationSizing { FormPresentationSizing() }
}

extension PresentationSizing where Self == PagePresentationSizing {
    public static var page: PagePresentationSizing { PagePresentationSizing() }
}

nonisolated extension View {
    /// Says how big the sheet this view is in is (`SwiftUI.View.presentationSizing(_:)`).
    nonisolated public func presentationSizing(_ sizing: some PresentationSizing) -> some View {
        transformPreference(PresentationSettingsKey.self) { $0.sizing = $0.sizing ?? sizing }
    }
}

// MARK: - Previews & Contexts

public protocol PreviewContext: Sendable {}

public protocol PreviewContextKey {
    associatedtype Value: Sendable
    static var defaultValue: Value { get }
}

public struct PreviewModifierContent<Modifier: PreviewModifier>: _RemoveGlobalActorIsolation, View {
    public var body: AnyView {
        AnyView(EmptyView())
    }
}

@MainActor @preconcurrency public protocol PreviewModifier: Sendable {
    associatedtype Context: Sendable = Void
    associatedtype Body: View

    typealias Content = PreviewModifierContent<Self>

    @ViewBuilder func body(content: Content, context: Context) -> Self.Body
}

// MARK: - Preview Internal Types

public struct _Preview: Sendable, Equatable {
    public init() {}
}

public struct _Previewable: Sendable, Equatable {
    public init() {}
}

public final class _PreviewHost: @unchecked Sendable {
    public init() {}
}
