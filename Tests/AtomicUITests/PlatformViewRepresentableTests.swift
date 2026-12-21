import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Platform View Representable Tests")
@MainActor
struct PlatformViewRepresentableTests {

    // Mock platform types
    final class MockPlatformView: @unchecked Sendable {}
    final class MockPlatformViewController: @unchecked Sendable {}
    final class MockPlatformGestureRecognizer: @unchecked Sendable {}

    // 1. NSViewRepresentable
    struct MyViewRepresentable: NSViewRepresentable {
        typealias NSViewType = MockPlatformView

        func makeNSView(context: Context) -> MockPlatformView {
            MockPlatformView()
        }

        func updateNSView(_ nsView: MockPlatformView, context: Context) {}
    }

    @Test("NSViewRepresentable protocol and Context")
    func nsViewRepresentableBasics() {
        let representable = MyViewRepresentable()
        let context = NSViewRepresentableContext<MyViewRepresentable>()
        let view = representable.makeNSView(context: context)
        representable.updateNSView(view, context: context)

        #expect(type(of: representable.body) == AnyView.self)
    }

    // 2. NSViewControllerRepresentable
    struct MyViewControllerRepresentable: NSViewControllerRepresentable {
        typealias NSViewControllerType = MockPlatformViewController

        func makeNSViewController(context: Context) -> MockPlatformViewController {
            MockPlatformViewController()
        }

        func updateNSViewController(_ nsViewController: MockPlatformViewController, context: Context) {}
    }

    @Test("NSViewControllerRepresentable protocol and Context")
    func nsViewControllerRepresentableBasics() {
        let representable = MyViewControllerRepresentable()
        let context = NSViewControllerRepresentableContext<MyViewControllerRepresentable>()
        let controller = representable.makeNSViewController(context: context)
        representable.updateNSViewController(controller, context: context)

        #expect(type(of: representable.body) == AnyView.self)
    }

    // 3. NSGestureRecognizerRepresentable & CoordinateSpaceConverter
    struct MyGestureRepresentable: NSGestureRecognizerRepresentable {
        typealias NSGestureRecognizerType = MockPlatformGestureRecognizer

        func makeNSGestureRecognizer(context: Context) -> MockPlatformGestureRecognizer {
            MockPlatformGestureRecognizer()
        }

        func updateNSGestureRecognizer(_ nsGestureRecognizer: MockPlatformGestureRecognizer, context: Context) {}
    }

    @Test("NSGestureRecognizerRepresentable and CoordinateSpaceConverter")
    func nsGestureRecognizerRepresentableBasics() {
        let representable = MyGestureRepresentable()
        let context = NSGestureRecognizerRepresentableContext<MyGestureRepresentable>()
        let recognizer = representable.makeNSGestureRecognizer(context: context)
        representable.updateNSGestureRecognizer(recognizer, context: context)

        let converter = NSGestureRecognizerRepresentableCoordinateSpaceConverter()
        #expect(type(of: converter) == NSGestureRecognizerRepresentableCoordinateSpaceConverter.self)
    }

    // 4. UIGestureRecognizerRepresentable & CoordinateSpaceConverter
    struct MyUIGestureRepresentable: UIGestureRecognizerRepresentable {
        typealias UIGestureRecognizerType = MockPlatformGestureRecognizer

        func makeUIGestureRecognizer(context: Context) -> MockPlatformGestureRecognizer {
            MockPlatformGestureRecognizer()
        }

        func updateUIGestureRecognizer(_ uiGestureRecognizer: MockPlatformGestureRecognizer, context: Context) {}
    }

    @Test("UIGestureRecognizerRepresentable and CoordinateSpaceConverter")
    func uiGestureRecognizerRepresentableBasics() {
        let representable = MyUIGestureRepresentable()
        let context = UIGestureRecognizerRepresentableContext<MyUIGestureRepresentable>()
        let recognizer = representable.makeUIGestureRecognizer(context: context)
        representable.updateUIGestureRecognizer(recognizer, context: context)

        let converter = UIGestureRecognizerRepresentableCoordinateSpaceConverter()
        #expect(type(of: converter) == UIGestureRecognizerRepresentableCoordinateSpaceConverter.self)
    }

    // 5. _PlatformViewRepresentableLayoutOptions
    @Test("_PlatformViewRepresentableLayoutOptions basics")
    func platformViewLayoutOptionsBasics() {
        let options = _PlatformViewRepresentableLayoutOptions()
        #expect(type(of: options) == _PlatformViewRepresentableLayoutOptions.self)
    }
}
