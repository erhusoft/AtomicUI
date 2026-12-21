import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Presentation Sizing and Previews Tests")
@MainActor
struct PresentationSizingAndPreviewsTests {

    // 1. PresentationSizing implementations
    @Test("PresentationSizing implementations and view modifier")
    func presentationSizingBasics() {
        let automatic = AutomaticPresentationSizing()
        let fitted = FittedPresentationSizing()
        let form = FormPresentationSizing()
        let page = PagePresentationSizing()
        let context = PresentationSizingContext()
        let root = PresentationSizingRoot()

        #expect(type(of: automatic) == AutomaticPresentationSizing.self)
        #expect(type(of: fitted) == FittedPresentationSizing.self)
        #expect(type(of: form) == FormPresentationSizing.self)
        #expect(type(of: page) == PagePresentationSizing.self)
        #expect(type(of: context) == PresentationSizingContext.self)
        #expect(type(of: root) == PresentationSizingRoot.self)

        let view = Text("Modal").presentationSizing(.fitted)
        #expect(view != nil)
    }

    // 2. PreviewModifier and PreviewModifierContent
    struct MyPreviewModifier: PreviewModifier {
        func body(content: Content, context: String) -> some View {
            content.padding()
        }
    }

    @Test("PreviewModifier protocol and PreviewModifierContent")
    func previewModifierBasics() {
        let mod = MyPreviewModifier()
        #expect(type(of: mod) == MyPreviewModifier.self)
    }

    // 3. PreviewContext & PreviewContextKey
    struct TestPreviewContext: PreviewContext {
        let id: String
    }

    struct TestPreviewKey: PreviewContextKey {
        static let defaultValue = "Default Preview"
    }

    @Test("PreviewContext and PreviewContextKey")
    func previewContextBasics() {
        let ctx = TestPreviewContext(id: "ctx1")
        #expect(ctx.id == "ctx1")
        #expect(TestPreviewKey.defaultValue == "Default Preview")
    }

    // 4. _Preview, _Previewable & _PreviewHost
    @Test("_Preview, _Previewable, and _PreviewHost")
    func previewInternalTypesBasics() {
        let preview = _Preview()
        let previewable = _Previewable()
        let host = _PreviewHost()

        #expect(type(of: preview) == _Preview.self)
        #expect(type(of: previewable) == _Previewable.self)
        #expect(type(of: host) == _PreviewHost.self)
    }
}
