@_spi(Host) import AtomicCore

/// A container view that you can use to add hierarchy to certain collection views (`SwiftUI.Section`).
public struct Section<Parent: View, Content: View, Footer: View>: View {
    public typealias Body = VStack<TupleView<(Parent, Content, Footer)>>

    public let header: Parent
    public let content: Content
    public let footer: Footer

    public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Parent,
        @ViewBuilder footer: () -> Footer
    ) {
        self.header = header()
        self.content = content()
        self.footer = footer()
    }

    public var body: VStack<TupleView<(Parent, Content, Footer)>> {
        VStack(alignment: .leading, spacing: 0) {
            header
            content
            footer
        }
    }

    /// A section of a lazy stack makes its rows as they are needed, as the stack does.
    nonisolated public static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        _makeBody(view: view, inputs: inputs.passingLaziness())
    }
}

extension Section where Parent == EmptyView, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content) {
        self.header = EmptyView()
        self.content = content()
        self.footer = EmptyView()
    }
}

extension Section where Footer == EmptyView {
    public init(
        @ViewBuilder header: () -> Parent,
        @ViewBuilder content: () -> Content
    ) {
        self.header = header()
        self.content = content()
        self.footer = EmptyView()
    }

    public init(
        _ titleKey: String,
        @ViewBuilder content: () -> Content
    ) where Parent == Text {
        self.header = Text(titleKey)
        self.content = content()
        self.footer = EmptyView()
    }
}

extension Section: _SectionProducing {
    public var _sectionHeader: any View { header }
    public var _sectionContent: any View { content }
    public var _sectionFooter: any View { footer }
}
