import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Automatic Styles Extended Tests")
@MainActor
struct AutomaticStylesExtendedTests {

    @Test("AutomaticFormStyle creation")
    func automaticFormStyleBasics() {
        let style = AutomaticFormStyle()
        #expect(type(of: style) == AutomaticFormStyle.self)
    }

    @Test("AutomaticLabeledContentStyle creation")
    func automaticLabeledContentStyleBasics() {
        let style = AutomaticLabeledContentStyle()
        #expect(type(of: style) == AutomaticLabeledContentStyle.self)
    }

    @Test("AutomaticNavigationSplitViewStyle creation")
    func automaticNavigationSplitViewStyleBasics() {
        let style = AutomaticNavigationSplitViewStyle()
        #expect(type(of: style) == AutomaticNavigationSplitViewStyle.self)
    }

    @Test("AutomaticNavigationTransition creation")
    func automaticNavigationTransitionBasics() {
        let transition = AutomaticNavigationTransition()
        #expect(type(of: transition) == AutomaticNavigationTransition.self)
    }

    @Test("AutomaticPresentationSizing creation")
    func automaticPresentationSizingBasics() {
        let sizing = AutomaticPresentationSizing()
        #expect(type(of: sizing) == AutomaticPresentationSizing.self)
    }

    @Test("AutomaticTableStyle creation")
    func automaticTableStyleBasics() {
        let style = AutomaticTableStyle()
        #expect(type(of: style) == AutomaticTableStyle.self)
    }

    @Test("AutomaticTextEditorStyle creation")
    func automaticTextEditorStyleBasics() {
        let style = AutomaticTextEditorStyle()
        #expect(type(of: style) == AutomaticTextEditorStyle.self)
    }
}
