import Testing
import Foundation
@_spi(Host) @testable import AtomicUI
import AtomicCore

private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) {
        self.value = value
    }
}

@Suite("Window Actions, Outlines, Pencil, and Presentation Types Tests")
@MainActor
struct WindowActionsAndPencilPresentationTests {

    @Test("OpenSettingsAction, OpenWindowAction, PushWindowAction, and RefreshAction")
    @MainActor
    func testWindowActions() async {
        let openedSettings = Box(false)
        let settingsAction = OpenSettingsAction {
            openedSettings.value = true
        }
        settingsAction()
        #expect(openedSettings.value == true)

        let openedWindowId = Box<String?>(nil)
        let windowAction = OpenWindowAction { id, _ in
            openedWindowId.value = id
        }
        windowAction(id: "main-window")
        #expect(openedWindowId.value == "main-window")

        let pushedWindowId = Box<String?>(nil)
        let pushAction = PushWindowAction { id in
            pushedWindowId.value = id
        }
        pushAction(id: "detail-window")
        #expect(pushedWindowId.value == "detail-window")

        let refreshed = Box(false)
        let refreshAction = RefreshAction {
            refreshed.value = true
        }
        await refreshAction()
        #expect(refreshed.value == true)
    }

    @Test("OrnamentAttachmentAnchor and PresentedWindowContent")
    func testOrnamentAndPresentedWindow() {
        let anchor = OrnamentAttachmentAnchor.topLeading
        #expect(anchor == .topLeading)
        #expect(OrnamentAttachmentAnchor.bottomTrailing == .bottomTrailing)

        let presented = PresentedWindowContent(id: "win1")
        #expect(presented.id == "win1")
    }

    @Test("OutlineGroup and OutlineSubgroupChildren")
    @MainActor
    func testOutlineGroup() {
        struct Node: Identifiable {
            let id: Int
            let name: String
            var children: [Node]?
        }

        let root = Node(id: 1, name: "Root", children: [
            Node(id: 2, name: "Leaf", children: nil)
        ])

        let outline = OutlineGroup([root], children: \.children) { node in
            Text(node.name)
        }
        #expect(outline.nodes.map(\.id) == [AnyHashable(1)])
        #expect(outline.nodes[0].children?().map(\.id) == [AnyHashable(2)])
        #expect(outline.nodes[0].children?()[0].children == nil)
    }

    @Test("PalettePickerStyle, PaletteSelectionEffect, and PopUpButtonPickerStyle")
    func testPaletteAndPopUpStyles() {
        let palette = PalettePickerStyle()
        #expect(type(of: palette) == PalettePickerStyle.self)

        let popUp = PopUpButtonPickerStyle()
        #expect(type(of: popUp) == PopUpButtonPickerStyle.self)

        let effect = PaletteSelectionEffect.automatic
        #expect(effect == .automatic)
        #expect(PaletteSelectionEffect.custom == .custom)
    }

    @Test("PasteButton view")
    @MainActor
    func testPasteButton() {
        var pasted = false
        let btn = PasteButton(supportedContentTypes: ["public.plain-text"]) { _ in
            pasted = true
        }
        let _ = btn.body
    }

    @Test
    func pencilLocationSupportsPlatformPointMutation() {
        var pose = PencilHoverPose(location: CGPoint(x: 10, y: 20), altitude: 0.5, azimuth: 1)
        pose.location.x = -3.5
        let expected = PencilHoverPose(location: CGPoint(x: -3.5, y: 20), altitude: 0.5, azimuth: 1)
        #expect(pose.location == expected.location)
        #expect(Set([pose, expected]).count == 1)
    }

    @Test("PencilDoubleTapGestureValue, PencilHoverPose, PencilPreferredAction, and PencilSqueezeGestureValue")
    func testPencilTypes() {
        let doubleTap = PencilDoubleTapGestureValue()
        #expect(type(of: doubleTap) == PencilDoubleTapGestureValue.self)

        let hoverPose = PencilHoverPose(location: CGPoint(x: 10, y: 20), altitude: 0.5, azimuth: 1.0)
        #expect(hoverPose.location == CGPoint(x: 10, y: 20))
        #expect(hoverPose.altitude == 0.5)

        let action = PencilPreferredAction.switchEraser
        #expect(action == .switchEraser)
        #expect(PencilPreferredAction.showColorPalette == .showColorPalette)

        let squeeze = PencilSqueezeGestureValue(phase: .began)
        #expect(squeeze.phase == .began)
    }

    @Test("PlaceholderTextShapeStyle and PointerStyle")
    func testShapeAndPointerStyles() {
        let shape = PlaceholderTextShapeStyle()
        #expect(type(of: shape) == PlaceholderTextShapeStyle.self)

        let pointer = PointerStyle.default
        #expect(pointer == .default)
        #expect(PointerStyle.horizontalText == .horizontalText)
    }

    @Test("PresentationAdaptation, BackgroundInteraction, and ContentInteraction")
    func testPresentationInteractions() {
        let adapt = PresentationAdaptation.sheet
        #expect(adapt == .sheet)
        #expect(PresentationAdaptation.popover == .popover)

        let bg = PresentationBackgroundInteraction.enabled
        #expect(bg == .enabled)
        #expect(PresentationBackgroundInteraction.disabled == .disabled)

        let content = PresentationContentInteraction.automatic
        #expect(content == .automatic)
        #expect(PresentationContentInteraction.resizes == .resizes)
    }

    @Test("PreviewDevice, ProgressiveImmersionAspectRatio, RemoteDeviceIdentifier, and RemoteImmersiveSpace")
    func testDevicesAndRemoteImmersion() {
        let device = PreviewDevice(rawValue: "iPhone 15 Pro")
        #expect(device.rawValue == "iPhone 15 Pro")

        let ratio = ProgressiveImmersionAspectRatio(width: 16, height: 9)
        #expect(ratio.width == 16)
        #expect(ratio.height == 9)

        let remoteId = RemoteDeviceIdentifier(id: "device-xyz")
        #expect(remoteId.id == "device-xyz")

        let space = RemoteImmersiveSpace(identifier: "space-1")
        #expect(space.identifier == "space-1")
    }
}
