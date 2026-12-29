@_spi(Host) import AtomicCore

/// A container for grouping controls used for data entry, such as in settings or inspectors (`SwiftUI.Form`).
public struct Form<Content: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.formStyle) private var style
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._scrollContentBackground) private var backgroundVisibility
    @Environment(\._detailStackHost) private var detailStackHost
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
        let style: any FormStyle = styleInUse == type(of: style) ? AutomaticFormStyle() : style
        if style is ColumnsFormStyle || style is AutomaticFormStyle {
            return AnyView(
                _FormColumnsLayout() { content }
                    .environment(\._formLayout, .columns)
            )
        }
        let dark = colorScheme == .dark
        let pageFill = Color(white: dark ? 40.0 / 255 : 246.0 / 255)
        let cardFill = dark ? Color(white: 1, opacity: 0.014) : Color(white: 0, opacity: 0.016)
        let cardBorder = dark ? Color(white: 1, opacity: 0.151) : Color(white: 0, opacity: 0.054)
        let line = Color(white: dark ? 1 : 0, opacity: 0.047)
        let grouped = ScrollView(.vertical) {
            Group(sections: content) { sections in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                        VStack(alignment: .leading, spacing: 10) {
                            if !section.header.isEmpty {
                                section.header
                                    .font(.body.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    ._accessibility(.heading)
                            }
                            if !section.content.isEmpty {
                                VStack(alignment: .leading, spacing: 1) {
                                    let rows = Array(section.content)
                                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                        row
                                            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .padding(10)
                                            .backgroundPreferenceValue(_PressedRowKey.self) { isPressed in
                                                if isPressed {
                                                    let top = index == 0 ? 5.0 : 0, bottom = index + 1 == rows.count ? 5.0 : 0
                                                    UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                                                           bottomTrailingRadius: bottom, topTrailingRadius: top, style: .circular)
                                                        .fill(Color.primary.opacity(0.035))
                                                }
                                            }
                                            .overlay(alignment: .bottom) {
                                                if index + 1 < rows.count {
                                                    line.frame(height: 1).padding(.horizontal, 10).offset(y: 1)
                                                }
                                            }
                                    }
                                }
                                .background(RoundedRectangle(cornerRadius: 5, style: .circular).fill(cardFill))
                                .overlay(RoundedRectangle(cornerRadius: 5, style: .circular).strokeBorder(cardBorder, lineWidth: 1))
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
            ._accessibilityContainer(.group)
        }
        .transformEnvironment(\._scrollSettings) { $0.barIsInMargins = true }
        .background(backgroundVisibility == .hidden || (backgroundVisibility == .automatic && detailStackHost != nil) ? .clear : pageFill)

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
