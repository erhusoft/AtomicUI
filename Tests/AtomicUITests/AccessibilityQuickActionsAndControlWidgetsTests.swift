import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Accessibility Quick Actions and Control Widgets Tests")
@MainActor
struct AccessibilityQuickActionsAndControlWidgetsTests {

    // 1. AccessibilityQuickActionStyles
    @Test("AccessibilityQuickActionStyle and variants")
    func accessibilityQuickActionStyleBasics() {
        let outlineStyle = AccessibilityQuickActionOutlineStyle()
        let promptStyle = AccessibilityQuickActionPromptStyle()
        let internalStyle = _AccessibilityQuickActionStyle()

        #expect(type(of: outlineStyle) == AccessibilityQuickActionOutlineStyle.self)
        #expect(type(of: promptStyle) == AccessibilityQuickActionPromptStyle.self)
        #expect(type(of: internalStyle) == _AccessibilityQuickActionStyle.self)
    }

    // 2. View modifier accessibilityQuickActionStyle
    @Test("View accessibilityQuickActionStyle modifier")
    func viewAccessibilityQuickActionStyleModifier() {
        let view = Text("Quick Action").accessibilityQuickActionStyle(.outline)
        #expect(view != nil)

        let viewPrompt = Text("Quick Action").accessibilityQuickActionStyle(.prompt)
        #expect(viewPrompt != nil)
    }

    // 3. ControlWidget protocols and builders
    struct MyControlWidget: ControlWidget {
        var body: some ControlWidgetConfiguration {
            EmptyControlWidgetConfiguration()
        }
    }

    @Test("ControlWidget and EmptyControlWidgetConfiguration")
    func controlWidgetBasics() {
        let widget = MyControlWidget()
        #expect(type(of: widget.body) == EmptyControlWidgetConfiguration.self)
    }

    // 4. ControlWidgetTemplate and EmptyControlWidgetTemplate
    struct MyTemplateWidget: ControlWidgetTemplate {
        var body: some ControlWidgetTemplate {
            EmptyControlWidgetTemplate()
        }
    }

    @Test("ControlWidgetTemplate and EmptyControlWidgetTemplate")
    func controlWidgetTemplateBasics() {
        let template = MyTemplateWidget()
        #expect(type(of: template.body) == EmptyControlWidgetTemplate.self)
    }

    // 5. _ControlWidgetAdaptor
    @Test("_ControlWidgetAdaptor basics")
    func controlWidgetAdaptorBasics() {
        let widget = MyControlWidget()
        let adaptor = _ControlWidgetAdaptor(widget)
        #expect(type(of: adaptor) == _ControlWidgetAdaptor<MyControlWidget>.self)
    }
}
