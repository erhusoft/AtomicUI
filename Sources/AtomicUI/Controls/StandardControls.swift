import Foundation
import AtomicCore

// MARK: - ColorPicker

/// A control used to select a color (`SwiftUI.ColorPicker`).
public struct ColorPicker<Label: View>: View {
    public let titleKey: LocalizedStringKey?
    public let label: Label
    public let selection: Binding<Color>
    public let supportsOpacity: Bool

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Color>,
        supportsOpacity: Bool = true
    ) where Label == Text {
        self.titleKey = titleKey
        self.label = Text(titleKey)
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Color>,
        supportsOpacity: Bool = true
    ) where Label == Text {
        self.titleKey = nil
        self.label = Text(title)
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    public init(
        selection: Binding<Color>,
        supportsOpacity: Bool = true,
        @ViewBuilder label: () -> Label
    ) {
        self.titleKey = nil
        self.label = label()
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    public var body: AnyView {
        AnyView(
            HStack {
                label
            }
        )
    }
}

// MARK: - ControlGroup Styles & Protocol

/// A control group style that presents controls in a compact popup menu (`SwiftUI.CompactMenuControlGroupStyle`).
public struct CompactMenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        configuration.content
    }
}

/// A control group style that presents controls in a menu (`SwiftUI.MenuControlGroupStyle`).
public struct MenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        configuration.content
    }
}

/// A control group style for navigation controls (`SwiftUI.NavigationControlGroupStyle`).
public struct NavigationControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        configuration.content
    }
}

/// A control group style that formats controls into a palette (`SwiftUI.PaletteControlGroupStyle`).
public struct PaletteControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        configuration.content
    }
}

// MARK: - LabeledControlGroupContent

/// Content wrapper for labeled control groups (`SwiftUI.LabeledControlGroupContent`).
public struct LabeledControlGroupContent<Label: View, Content: View>: View {
    public let label: Label
    public let content: Content

    public init(label: Label, content: Content) {
        self.label = label
        self.content = content
    }

    public var body: some View {
        HStack {
            label
            content
        }
    }
}

// MARK: - ControlGroup

/// A container that presents related controls together (`SwiftUI.ControlGroup`).
public struct ControlGroup<Content: View>: View {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: AnyView {
        AnyView(
            HStack {
                content
            }
        )
    }
}

// MARK: - DisclosureGroup

/// A view that shows or hides another content view (`SwiftUI.DisclosureGroup`).
public struct DisclosureGroup<Label: View, Content: View>: View {
    public let label: Label
    public let content: Content
    private let external: Binding<Bool>?
    /// Whether it is open, when nobody outside keeps it.
    @State private var ownExpansion = false

    public var isExpanded: Binding<Bool> { external ?? $ownExpansion }

    private init(external: Binding<Bool>?, label: Label, content: Content) {
        self.external = external
        self.label = label
        self.content = content
    }

    public init(
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.init(external: isExpanded, label: label(), content: content())
    }

    public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.init(external: nil, label: label(), content: content())
    }

    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(external: nil, label: Text(titleKey), content: content())
    }

    public init(
        _ titleKey: LocalizedStringKey,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(external: isExpanded, label: Text(titleKey), content: content())
    }

    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(external: nil, label: Text(title), content: content())
    }

    public init<S: StringProtocol>(
        _ title: S,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(external: isExpanded, label: Text(title), content: content())
    }

    public var body: AnyView {
        let expanded = isExpanded
        return AnyView(
            VStack(alignment: .leading) {
                Button {
                    expanded.wrappedValue.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: expanded.wrappedValue ? "chevron.down" : "chevron.right")
                            .frame(width: 12)
                        label
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                if expanded.wrappedValue {
                    VStack(alignment: .leading) {
                        content
                    }
                    .padding(.leading, 18)
                }
            }
        )
    }
}

// MARK: - ContentUnavailableView

/// An interface element that indicates content is missing or unavailable (`SwiftUI.ContentUnavailableView`).
public struct ContentUnavailableView<LabelView: View, Description: View, Actions: View>: View {
    public let label: LabelView
    public let description: Description
    public let actions: Actions

    public init(
        @ViewBuilder label: () -> LabelView,
        @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    public init<S: StringProtocol>(
        _ title: S,
        image: String? = nil,
        description: Description = EmptyView()
    ) where LabelView == Label<Text, Image>, Actions == EmptyView {
        self.label = Label(title: { Text(title) }, icon: { Image(image ?? "") })
        self.description = description
        self.actions = EmptyView()
    }

    public init<S: StringProtocol>(
        _ title: S,
        systemImage: String,
        description: Description = EmptyView()
    ) where LabelView == Label<Text, Image>, Actions == EmptyView {
        self.label = Label(title: { Text(title) }, icon: { Image(systemName: systemImage) })
        self.description = description
        self.actions = EmptyView()
    }

    public var body: AnyView {
        AnyView(
            VStack {
                label
                description
                actions
            }
        )
    }
}

public extension ContentUnavailableView where LabelView == Label<Text, Image>, Description == Text, Actions == EmptyView {
    static func search(text: String) -> ContentUnavailableView<Label<Text, Image>, Text, EmptyView> {
        ContentUnavailableView(
            "No Results for '\(text)'",
            systemImage: "magnifyingglass",
            description: Text("Check the spelling or try a new search.")
        )
    }
}

// MARK: - ContextMenu & Modifiers

/// A container that defines a contextual menu (`SwiftUI.ContextMenu`).
public struct ContextMenu<MenuItems: View>: View {
    public let menuItems: MenuItems

    public init(@ViewBuilder menuItems: () -> MenuItems) {
        self.menuItems = menuItems()
    }

    public var body: some View {
        menuItems
    }
}

/// Modifiers for context menus on table rows.
public struct _ContextMenuTableRowModifier<Value: Identifiable>: _TableRowContentModifier {
    public typealias Content = TableRow<Value>
    public typealias Body = TableRow<Value>

    public init() {}
    public func body(content: TableRow<Value>) -> TableRow<Value> {
        content
    }
}

public struct _ContextMenuPreviewTableRowModifier<Value: Identifiable>: _TableRowContentModifier {
    public typealias Content = TableRow<Value>
    public typealias Body = TableRow<Value>

    public init() {}
    public func body(content: TableRow<Value>) -> TableRow<Value> {
        content
    }
}

// MARK: - ActionSheet

/// A representation of an action sheet presentation (`SwiftUI.ActionSheet`).
public struct ActionSheet: Sendable {
    public struct Button: Sendable {
        public let label: Text
        public let action: (@Sendable () -> Void)?

        public static func `default`(_ label: Text, action: (@Sendable () -> Void)? = nil) -> Button {
            Button(label: label, action: action)
        }

        public static func cancel(_ label: Text = Text("Cancel"), action: (@Sendable () -> Void)? = nil) -> Button {
            Button(label: label, action: action)
        }

        public static func destructive(_ label: Text, action: (@Sendable () -> Void)? = nil) -> Button {
            Button(label: label, action: action)
        }
    }

    public let title: Text
    public let message: Text?
    public let buttons: [Button]

    public init(title: Text, message: Text? = nil, buttons: [Button] = []) {
        self.title = title
        self.message = message
        self.buttons = buttons
    }
}
