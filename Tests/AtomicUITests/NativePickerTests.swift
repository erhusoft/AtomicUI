#if os(macOS)
import Testing
import AppKit
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct NativePickerTests {
    private func control<V: View>(_ kind: RenderControl.Kind, in screen: Screen<V>) throws -> (RenderControl, NSRect) {
        let item = try #require(screen.hosting.presentedItems.first { item in
            if case let .control(control)? = item.content { return control.kind == kind }
            return false
        })
        guard case let .control(control)? = item.content else { throw CancellationError() }
        return (control, NSRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height))
    }

    @Test func theSegmentedControlFillsTheRestAtTheHeightOfItsControlSize() throws {
        for (size, height) in [(ControlSize.mini, 15.0), (.small, 18.0), (.regular, 22.0), (.large, 30.0)] {
            let screen = Screen(Picker("Vista", selection: .constant(1)) {
                Text("Lista").tag(0)
                Text("Iconos").tag(1)
            }.pickerStyle(.segmented).frame(width: 180).controlSize(size))
            let (_, track) = try control(.segmentedPicker, in: screen)
            #expect(abs(track.height - height) <= 2, "\(size) lays a \(height) point picker")
        }
    }

    @Test func theSegmentsGetTheWidthsSwiftUILaysThemAt() {
        // Segment widths stay stable regardless of which segment is selected so titles never shift on click.
        let w0 = _SegmentedLayout.segmentWidths(textWidths: [27, 39, 42], selected: 0, inside: 153, size: .regular)
        let w1 = _SegmentedLayout.segmentWidths(textWidths: [27, 39, 42], selected: 1, inside: 153, size: .regular)
        let w2 = _SegmentedLayout.segmentWidths(textWidths: [27, 39, 42], selected: 2, inside: 153, size: .regular)
        #expect(w0 == w1 && w1 == w2)
        #expect(abs(w1.reduce(0, +) - 153) < 1)
        #expect(w1[2] >= 42 + 11)
        // When there is room to spare the segments share it equally.
        let equal = _SegmentedLayout.segmentWidths(textWidths: [26, 33], selected: 1, inside: 137, size: .small)
        #expect(abs(equal[0] - 68.5) < 1 && abs(equal[1] - 68.5) < 1)
    }

    @Test func theLabelSitsLeftOfTheControlAndVanishesWhenHidden() throws {
        let screen = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.pickerStyle(.segmented).frame(width: 200))
        let (_, track) = try control(.segmentedPicker, in: screen)
        let label = try #require(screen.texts.last { $0.string == "Vista" })
        #expect(label.x + 30 < track.minX && track.width > 100)
        let hidden = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.pickerStyle(.segmented).labelsHidden().frame(width: 200))
        #expect(!hidden.strings.contains("Vista"))
        let (_, bare) = try control(.segmentedPicker, in: hidden)
        #expect(bare.width > track.width)
    }

    @Test func aDisabledPickerDisablesItsControl() throws {
        let screen = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.pickerStyle(.segmented).disabled(true).frame(width: 200))
        let (track, _) = try control(.segmentedPicker, in: screen)
        #expect(track.isEnabled == false)
    }

    @Test func clickingASegmentSelectsIt() throws {
        struct Choices: View {
            @State private var choice = 0
            var body: some View {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Vista", selection: $choice) {
                        Text("Lista").tag(0)
                        Text("Iconos").tag(1)
                    }.pickerStyle(.segmented).frame(width: 200)
                    Text("choice \(choice)")
                }
            }
        }
        let screen = Screen(Choices())
        let (_, track) = try control(.segmentedPicker, in: screen)
        #expect(screen.strings.contains("choice 0"))
        screen.click(x: track.maxX - track.width / 4, y: track.midY)
        #expect(screen.strings.contains("choice 1"))
    }

    @Test func theMenuStyleDrawsThePopupBezel() throws {
        let screen = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.frame(width: 200))
        let (_, bezel) = try control(.popupButton, in: screen)
        var dump = ""
        for item in screen.hosting.presentedItems {
            dump += "\(item.frame.x)-\(item.size.width)x\(item.size.height) "
            if case .control? = item.content { dump += "[CTRL] " }
        }
        #expect(abs(bezel.height - 20) <= 2 && bezel.width > 100, "bezel is \(bezel) items: \(dump)")
        let dark = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.environment(\.colorScheme, .dark).frame(width: 200))
        let (_, darkBezel) = try control(.popupButton, in: dark)
        #expect(abs(darkBezel.height - 20) <= 2)
    }

    @Test func theLabelIsVerticallyCenteredWithALargePicker() throws {
        let menu = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.frame(width: 180).controlSize(.large))
        let (_, bezel) = try control(.popupButton, in: menu)
        let menuLabel = try #require(menu.hosting.presentedItems.first { item in
            if case let .text(s, _, _, _, _, _, _, _, _)? = item.content { return s == "Vista" }
            return false
        })
        let menuMidY = menuLabel.frame.y + menuLabel.size.height / 2
        #expect(abs(menuMidY - bezel.midY) <= 1.5, "label=\(menuLabel.frame)x\(menuLabel.size) bezel=\(bezel)")

        let segmented = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.pickerStyle(.segmented).frame(width: 180).controlSize(.large))
        let (_, track) = try control(.segmentedPicker, in: segmented)
        let segLabel = try #require(segmented.hosting.presentedItems.first { item in
            if case let .text(s, _, _, _, _, _, _, _, _)? = item.content { return s == "Vista" }
            return false
        })
        let segMidY = segLabel.frame.y + segLabel.size.height / 2
        #expect(abs(segMidY - track.midY) <= 1.5, "label=\(segLabel.frame)x\(segLabel.size) track=\(track)")
    }

    @Test func theMenuStyleOpensItsOptionsWhenPressed() throws {
        var menus: [[String]] = []
        let screen = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.frame(width: 200))
        screen.hosting.optionMenuPresenter = { titles, _, _ in menus.append(titles) }
        screen.settle()
        let (_, bezel) = try control(.popupButton, in: screen)
        screen.click(x: bezel.midX, y: bezel.midY)
        #expect(menus == [["Lista", "Iconos"]])
    }

    @Test func theTintReachesTheSegmentedControl() throws {
        let screen = Screen(Picker("Vista", selection: .constant(1)) {
            Text("Lista").tag(0)
            Text("Iconos").tag(1)
        }.pickerStyle(.segmented).tint(.red).frame(width: 200))
        let (track, _) = try control(.segmentedPicker, in: screen)
        let tint = try #require(track.tint)
        #expect(tint.red > tint.blue)
    }
}
#endif
