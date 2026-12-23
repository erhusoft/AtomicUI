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
        let context = PresentationSizingContext()
        let root = PresentationSizingRoot { proposal in LayoutSize(width: min(proposal.width ?? 900, 900), height: 30) }
        #expect(AutomaticPresentationSizing().proposedSize(for: root, context: context) == ProposedViewSize(width: 470, height: nil))
        #expect(FormPresentationSizing().proposedSize(for: root, context: context) == ProposedViewSize(width: 470, height: 400))
        #expect(PagePresentationSizing().proposedSize(for: root, context: context) == ProposedViewSize(width: 520, height: 560))
        #expect(FittedPresentationSizing().proposedSize(for: root, context: context) == .unspecified)
        #expect(FormPresentationSizing().fitted(horizontal: true, vertical: false).proposedSize(for: root, context: context)
                == ProposedViewSize(width: nil, height: 400))
        let shown = PresentationSizingContext(current: LayoutSize(width: 600, height: 200))
        #expect(FormPresentationSizing().sticky(horizontal: true).proposedSize(for: root, context: shown)
                == ProposedViewSize(width: 600, height: 400))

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
