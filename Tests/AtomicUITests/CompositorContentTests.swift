import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("CompositorContent and ImmersiveSpaceContent Tests")
struct CompositorContentTests {

    struct MyCompositorContent: CompositorContent {
        var compositorBody: some CompositorContent {
            AnyCompositorContent(self)
        }
    }

    struct CompositeCompositorContent: CompositorContent {
        @CompositorContentBuilder
        var compositorBody: some CompositorContent {
            MyCompositorContent()
            MyCompositorContent()
        }
    }

    struct MyImmersiveContent: ImmersiveSpaceContent {
        var immersiveSpaceBody: some ImmersiveSpaceContent {
            self
        }
    }

    struct CompositeImmersiveContent: ImmersiveSpaceContent {
        @ImmersiveSpaceContentBuilder
        var immersiveSpaceBody: some ImmersiveSpaceContent {
            MyImmersiveContent()
            MyImmersiveContent()
        }
    }

    @Test("CompositorContent protocol and AnyCompositorContent")
    func compositorContentBasics() {
        let content = MyCompositorContent()
        let anyContent = AnyCompositorContent(content)
        #expect(type(of: anyContent) == AnyCompositorContent.self)

        let composite = CompositeCompositorContent()
        #expect(type(of: composite.compositorBody) != nil)

        let adaptor = _CompositorContentBodyAdaptor(content: content)
        #expect(type(of: adaptor) == _CompositorContentBodyAdaptor<MyCompositorContent>.self)

        let limited = _LimitedAvailabilityCompositorContent(content: content)
        #expect(type(of: limited) == _LimitedAvailabilityCompositorContent<MyCompositorContent>.self)
    }

    @Test("ImmersiveSpaceContent and ImmersiveSpaceContentBuilder")
    func immersiveSpaceContentBasics() {
        let content = MyImmersiveContent()
        #expect(type(of: content) == MyImmersiveContent.self)

        let composite = CompositeImmersiveContent()
        #expect(type(of: composite.immersiveSpaceBody) != nil)
    }
}
