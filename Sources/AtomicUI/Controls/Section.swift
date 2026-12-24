@_spi(Host) import AtomicCore

/// A container view that you can use to add hierarchy to certain collection views (`SwiftUI.Section`).
public struct Section<Parent, Content, Footer> {
    public let header: Parent
    public let content: Content
    public let footer: Footer
    /// Whether its rows show, when that can change.
    var isExpanded: Binding<Bool>?

    init(_header header: Parent, content: Content, footer: Footer, isExpanded: Binding<Bool>? = nil) {
        self.header = header
        self.content = content
        self.footer = footer
        self.isExpanded = isExpanded
    }
}

/// Reads the header of a section as a heading.
public struct _HeadingModifier: _RemoveGlobalActorIsolation, ViewModifier {
    public func body(content: Content) -> some View { content._accessibility(.heading) }
}

extension Section: View where Parent: View, Content: View, Footer: View {
    public typealias Body = TupleView<(ModifiedContent<Parent, _HeadingModifier>, Content, Footer)>

    public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Parent,
        @ViewBuilder footer: () -> Footer
    ) {
        self.header = header()
        self.content = content()
        self.footer = footer()
    }

    /// Its pieces are arranged by the container around it, one after another.
    public var body: TupleView<(ModifiedContent<Parent, _HeadingModifier>, Content, Footer)> {
        ViewBuilder.buildBlock(header.modifier(_HeadingModifier()), content, footer)
    }
}

// The older ways to give the header and the footer, as values.
extension Section where Parent: View, Content: View, Footer: View {
    public init(header: Parent, footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { header }, footer: { footer })
    }
}

extension Section where Parent == EmptyView, Content: View, Footer: View {
    public init(footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { EmptyView() }, footer: { footer })
    }
}

extension Section where Parent: View, Content: View, Footer == EmptyView {
    public init(header: Parent, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { header }, footer: { EmptyView() })
    }
}

extension Section where Parent == EmptyView, Content: View, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content) {
        self.header = EmptyView()
        self.content = content()
        self.footer = EmptyView()
    }
}

extension Section where Parent == EmptyView, Content: View, Footer: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension Section where Parent: View, Content: View, Footer == EmptyView {
    public init(@ViewBuilder header: () -> Parent, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }

    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }

    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where Parent == Text {
        self.init(content: content, header: { Text(titleKey) }, footer: { EmptyView() })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where Parent == Text {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }

    /// A section that a list can open and close (`SwiftUI.Section.init(isExpanded:content:header:)`).
    public init(isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {
        self.init(content: content, header: header, footer: { EmptyView() })
        self.isExpanded = isExpanded
    }

    public init(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content)
    where Parent == Text {
        self.init(isExpanded: isExpanded, content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content)
    where Parent == Text {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }
}

extension Section: _SectionProducing where Parent: View, Content: View, Footer: View {
    public var _sectionHeader: any View { header }
    public var _sectionContent: any View { content }
    public var _sectionFooter: any View { footer }
}
