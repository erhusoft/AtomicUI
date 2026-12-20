import AtomicCore

/// A container for grouping controls used for data entry, such as in settings or inspectors (`SwiftUI.Form`).
public struct Form<Content: View>: View {
    @Environment(\.formStyle) private var style
    @Environment(\.colorScheme) private var colorScheme
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: AnyView {
        if style is ColumnsFormStyle {
            return AnyView(
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
            )
        }
        let dark = colorScheme == .dark
        let pageFill = dark ? Color(white: 1, opacity: 0.03) : Color(white: 1, opacity: 0.55)
        let cardFill = dark ? Color(white: 1, opacity: 0.05) : Color(white: 0, opacity: 0.025)
        let cardBorder = dark ? Color(white: 1, opacity: 0.10) : Color(white: 0, opacity: 0.07)
        let grouped = ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(sections: content) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        if !section.header.isEmpty {
                            section.header
                                .font(.headline)
                                .padding(.leading, 8)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            let rows = Array(section.content)
                            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                                if index > 0 {
                                    Divider()
                                        .padding(.horizontal, 10)
                                }
                                row
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 6).fill(cardFill))
                        .overlay(RoundedRectangle(cornerRadius: 5.5).stroke(cardBorder, lineWidth: 1).padding(0.5))
                        if !section.footer.isEmpty {
                            section.footer
                                .font(.footnote)
                                .padding(.leading, 8)
                        }
                    }
                }
            }
            .padding(.top, 24)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(pageFill)

        if style is GroupedFormStyle {
            return AnyView(grouped)
        }
        let configuration = FormStyleConfiguration(content: AnyView(content))
        func open<S: FormStyle>(_ s: S) -> AnyView {
            AnyView(s.makeBody(configuration: configuration))
        }
        return _openExistential(style, do: open)
    }
}
