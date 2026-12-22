import AtomicCore

/// A container for grouping controls used for data entry, such as in settings or inspectors (`SwiftUI.Form`).
public struct Form<Content: View>: View {
    @Environment(\.formStyle) private var style
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._scrollContentBackground) private var backgroundVisibility
    public let content: Content
    /// The style that draws the form it was made from, if a style made it.
    private var styleInUse: Any.Type?

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// The form a style is given, to draw it with something around (`SwiftUI.Form.init(_:)`).
    public init(_ configuration: FormStyleConfiguration) where Content == FormStyleConfiguration.Content {
        self.content = configuration.content
        self.styleInUse = configuration.styleInUse
    }

    public var body: AnyView {
        let style: any FormStyle = styleInUse == type(of: style) ? GroupedFormStyle() : style
        if style is ColumnsFormStyle {
            return AnyView(
                _FormColumnsLayout() { content }
                    .environment(\._formLayout, .columns)
            )
        }
        let dark = colorScheme == .dark
        let pageFill = dark ? Color(white: 1, opacity: 0.03) : Color(white: 0.96)
        let cardFill = dark ? Color(white: 1, opacity: 0.05) : Color(white: 0, opacity: 0.02)
        let cardBorder = dark ? Color(white: 1, opacity: 0.10) : Color(white: 0, opacity: 0.06)
        let grouped = ScrollView(.vertical) {
            Group(sections: content) { sections in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                        VStack(alignment: .leading, spacing: 10) {
                            if !section.header.isEmpty {
                                section.header
                                    .font(.headline)
                                    .padding(.horizontal, 10)
                            }
                            if !section.content.isEmpty {
                                VStack(alignment: .leading, spacing: 1) {
                                    let rows = Array(section.content)
                                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                        row
                                            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .padding(10)
                                            .overlay(alignment: .bottom) {
                                                if index + 1 < rows.count {
                                                    Divider().padding(.horizontal, 10).offset(y: 1)
                                                }
                                            }
                                    }
                                }
                                .background(RoundedRectangle(cornerRadius: 6).fill(cardFill))
                                .overlay(RoundedRectangle(cornerRadius: 5.5).stroke(cardBorder, lineWidth: 1).padding(0.5))
                            }
                            if !section.footer.isEmpty {
                                VStack(alignment: .trailing) { section.footer }
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                        }
                        // The boxes are close to each other unless there is text between them.
                        .padding(.top, index == 0 ? 0 : section.header.isEmpty && sections[index - 1].footer.isEmpty ? 10 : 30)
                    }
                }
            }
            .environment(\._formLayout, .grouped)
            .padding(20)
        }
        .background(backgroundVisibility == .hidden ? .clear : pageFill)

        if style is GroupedFormStyle {
            return AnyView(grouped)
        }
        var configuration = FormStyleConfiguration(content: AnyView(content))
        configuration.styleInUse = type(of: style)
        func open<S: FormStyle>(_ s: S) -> AnyView {
            AnyView(s.makeBody(configuration: configuration))
        }
        return _openExistential(style, do: open)
    }
}
