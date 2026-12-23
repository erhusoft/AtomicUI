#if os(macOS)
import AppKit
import CoreGraphics
import Testing
@testable import AtomicUI
import AtomicCore

/// Where the views marked in a content are.
@MainActor private final class Marks {
    nonisolated(unsafe) static var places: [String: CGRect] = [:]

    /// What the marks of `view` say, in a window of that size. The numbers expected are those of SwiftUI.
    static func read(_ view: some View, _ width: Double, _ height: Double) -> String {
        places = [:]
        let window = AppKit.NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: .borderless,
                                     backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = []
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
        defer { window.close() }
        return places.sorted { $0.key < $1.key }.map { name, place in
            "\(name) \(text(place.minX)),\(text(place.minY)) \(text(place.width))x\(text(place.height))"
        }.joined(separator: " | ")
    }

    /// The size `view` asks for.
    static func ideal(_ view: some View) -> String {
        let size = NSHostingView(rootView: view).fittingSize
        return "\(text(size.width))x\(text(size.height))"
    }

    private static func text(_ value: CGFloat) -> String {
        let value = (value * 100).rounded() / 100
        return value == value.rounded() ? "\(Int(value))" : "\(value)"
    }
}

private extension View {
    func mark(_ name: String) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Marks.places[name] = $0 }
    }
}

private struct Row: Identifiable { let id: Int }

/// Where views go, against the places SwiftUI gives them on the Mac.
@MainActor @Suite(.serialized) struct NativePlacementTests {
    private let c = Color.red

    @Test func zStackTakesTheSizeOfTheHighestPriority() {
        let view = ZStack {
            c.frame(width: 80, height: 60).mark("a")
            Text("uno").mark("b").layoutPriority(1)
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 110,20 80x60 | b 138.5,42 23x16 | o 138.5,42 23x16")
    }

    @Test func zStackAlignsTheOthersToIt() {
        let view = ZStack(alignment: .bottomTrailing) {
            c.frame(width: 80, height: 60).layoutPriority(1).mark("a")
            Text("uno").mark("b")
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 110,20 80x60 | b 167,64 23x16 | o 110,20 80x60")
    }

    @Test func anOverlayOfSeveralViewsIsAStackInDepth() {
        let view = c.frame(width: 100, height: 60).overlay(alignment: .bottomTrailing) {
            Text("uno").mark("a")
            c.frame(width: 20, height: 30).mark("b")
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 177,57 23x16 | b 178.5,50 20x30 | o 100,20 100x60")
    }

    @Test func severalViewsAtTheRootAreInAColumn() {
        let view = Group { Text("uno").mark("a"); Text("dos").mark("b"); c.frame(width: 10, height: 10).mark("c") }
        #expect(Marks.read(view, 300, 100) == "a 138.5,24.92 23x16 | b 138.5,40.92 23x16 | c 145,65.08 10x10")
    }

    @Test func aSpacerIsServedAfterTheOthers() {
        let view = HStack { Text("uno").mark("a"); Spacer(); Text("dos").mark("b") }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 0,42 23x16 | b 277,42 23x16 | o 0,42 300x16")
    }

    @Test func flexibleViewsShareTheRoomByTheirMinimum() {
        let view = HStack { c.frame(minWidth: 200).mark("a"); c.mark("b"); c.mark("c") }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 0,0 200x100 | b 208,0 42x100 | c 258,0 42x100 | o 0,0 300x100")
    }

    @Test func rowsOfAGridShareTheHeight() {
        let view = Grid {
            GridRow { c.mark("a"); Text("uno").mark("b") }
            GridRow { c.mark("c"); c.mark("d") }
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 0,0 146x45.92 | b 215.5,14.96 23x16 | c 0,54.08 146x45.92 | d 154,54.08 146x45.92 | o 0,0 300x100")
    }

    @Test func aGridRowWithoutRoomForItsMinimum() {
        let view = Grid {
            GridRow { c.frame(minHeight: 70).mark("a") }
            GridRow { c.mark("b") }
            GridRow { Text("uno").mark("c") }
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 0,0 300x70 | b 0,78 300x1.26 | c 138.5,84 23x16 | o 0,0 300x100")
    }

    @Test func panelsShareTheRoomByTheirMinimum() {
        let view = HSplitView { c.frame(minWidth: 200).mark("a"); c.mark("b") }.mark("o")
        #expect(Marks.read(view, 401, 100) == "a 0,0 267x100 | b 268,0 133x100 | o 0,0 401x100")
    }

    @Test func thePanelOfHigherPriorityTakesTheRoom() {
        let view = HSplitView { c.frame(minWidth: 60).mark("a"); c.mark("b").layoutPriority(1) }.mark("o")
        #expect(Marks.read(view, 401, 100) == "a 0,0 100x100 | b 101,0 300x100 | o 0,0 401x100")
    }

    @Test func panelsAreOneOnTopOfTheOther() {
        let view = VSplitView { c.mark("a"); c.frame(maxHeight: 60).mark("b") }.mark("o")
        #expect(Marks.read(view, 200, 301) == "a 0,0 200x240 | b 0,241 200x60 | o 0,0 200x301")
    }

    @Test func anInsetGoesBesideWithItsGap() {
        let view = c.mark("a").safeAreaInset(edge: .bottom) { Text("uno").mark("b") }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 0,0 300x79.26 | b 138.5,84 23x16 | o 0,0 300x100")
    }

    @Test func anInsetIsAlignedByItsGuide() {
        let view = c.mark("a").safeAreaInset(edge: .leading, alignment: .top) { Text("uno").mark("b") }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 31,0 269x100 | b 0,0 23x16 | o 0,0 300x100")
    }

    @Test func aButtonHasTheHeightOfItsSize() {
        let view = HStack {
            Button("Hola") {}.controlSize(.mini).mark("a")
            Button("Hola") {}.controlSize(.small).mark("b")
            Button("Hola") {}.mark("c")
            Button("Hola") {}.controlSize(.large).mark("d")
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 61,43.5 30x13 | b 99,42 36x16 | c 143,40 44x20 | d 195,36 44x28 | o 61,36 178x28")
    }

    @Test func aButtonGrowsWithItsLabel() {
        let view = HStack {
            Button {} label: { Text("Hola").font(.title) }.mark("a")
            Button {} label: { Text("Hola").font(.title) }.controlSize(.large).mark("b")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 142,36 54x28 | b 204,34.5 54x31 | o 142,34.5 116x31")
    }

    @Test func aButtonHasTheLineOfItsText() {
        let view = HStack(alignment: .firstTextBaseline) {
            Text("E").mark("e")
            Button("Hola") {}.mark("a")
            Button("Hola") {}.controlSize(.large).mark("b")
            Button("Hola") {}.controlSize(.mini).mark("c")
            Button {} label: { c.frame(width: 20, height: 8) }.mark("d")
            Button("i") {}.buttonBorderShape(.circle).mark("f")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 105,36.5 44x20 | b 157,32.5 44x28 | c 209,41.5 30x13 | d 247,36.5 36x20 | e 89,37.5 8x16 | f 291,47.5 20x20 | o 89,32.5 222x35")
    }

    @Test func aDatePickerHasTheLineOfItsText() {
        let view = HStack(alignment: .firstTextBaseline) {
            Text("E").mark("e")
            DatePicker("", selection: .constant(Date(timeIntervalSince1970: 0)), displayedComponents: .date).labelsHidden().mark("a")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 161,38 94x24 | e 145,42 8x16 | o 145,38 110x24")
    }

    @Test func aGuideIsToldWhereItWas() {
        let view = HStack(alignment: .firstTextBaseline) {
            Text("E").mark("e")
            VStack { Text("uno"); Text("dos") }.alignmentGuide(.firstTextBaseline) { $0[.firstTextBaseline] + 10 }.mark("a")
            Text("tres").font(.title).alignmentGuide(.firstTextBaseline) { $0[.firstTextBaseline] }.mark("b")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 174,34 23x32 | b 205,36 37x26 | e 158,44 8x16 | o 158,34 84x32")
    }

    @Test func aTabViewKeepsRoomForItsTabs() {
        let view = TabView { c.mark("a").tabItem { Text("Uno") }; c.tabItem { Text("Dos") } }.mark("o")
        #expect(Marks.read(view, 300, 200) == "a 3,27 294x170 | o 0,0 300x200")
    }

    @Test func aControlSizeChangesTheFontOfTexts() {
        let view = VStack {
            Text("Hola").controlSize(.mini).mark("a")
            Text("Hola").controlSize(.small).mark("b")
            Text("Hola").controlSize(.large).mark("c")
            Text("Hola").font(.body).controlSize(.mini).mark("d")
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 140,21 20x11 | b 138,32 24x14 | c 136,46 28x16 | d 136,63 28x16 | o 136,21 28x58")
    }

    @Test func aRowOfAListPutsItsControlAtTheEnd() {
        let view = List { LabeledContent { Text("valor").mark("v") } label: { Text("Nombre").mark("l") } }.mark("o")
        #expect(Marks.read(view, 300, 100) == "l 16,14 49x16 | o 0,0 300x100 | v 254,14 30x16")
    }

    @Test func aGroupedFormPutsItsControlsAtTheEnd() {
        let view = Form {
            Toggle(isOn: .constant(true)) { Text("Uno").mark("l") }
            TextField("", text: .constant("x")).mark("f")
            LabeledContent { Text("v").mark("v") } label: { Text("Dos").mark("m") }
        }.formStyle(.grouped).mark("o")
        #expect(Marks.read(view, 400, 200) == "f 30,68 340x16 | l 30,30 25x16 | m 30,105 24x16 | o 0,0 400x200 | v 363,105 7x16")
    }

    @Test func aLowerPanelGivesWayToTheOneOfHigherPriority() {
        let view = HSplitView {
            c.frame(minWidth: 60).mark("a")
            c.frame(minWidth: 80).mark("b").layoutPriority(1)
        }.mark("o")
        #expect(Marks.read(view, 171, 100) == "a 0,0 90x100 | b 91,0 80x100 | o 0,0 171x100")
    }

    @Test func theMarkOfAMenuIsItsText() {
        let view = HStack(alignment: .firstTextBaseline) {
            Text("E").mark("e")
            Picker("", selection: .constant(1)) { Text("Uno").tag(1) }.labelsHidden().fixedSize().mark("a")
            Toggle("", isOn: .constant(true)).labelsHidden().mark("b")
        }.mark("o")
        #expect(Marks.read(view, 300, 100) == "a 118.5,40 57x20 | b 183.5,40 14x14 | e 102.5,41 8x16 | o 102.5,40 95x20")
    }

    @Test func aGroupedRowIsAsHighAsItsMenu() {
        let view = Form {
            Picker("", selection: .constant(1)) { Text("Uno").tag(1) }.labelsHidden().controlSize(.large).mark("a")
            Picker("Dos", selection: .constant(1)) { Text("Uno").tag(1) }.mark("b")
        }.formStyle(.grouped).mark("o")
        #expect(Marks.read(view, 300, 200) == "a 30,30 57x28 | b 30,79 240x16 | o 0,0 300x200")
    }

    @Test func sectionsOfAListAreApart() {
        let view = List {
            Section { Text("c").mark("c") }
            Section { Text("d").mark("d") } header: { Text("i").mark("i") }
        }.mark("o")
        #expect(Marks.read(view, 300, 200) == "c 16,14 8x16 | d 16,86 8x16 | i 16,61 4x14 | o 0,0 300x200")
    }

    @Test func aSectionAfterLooseRowsIsApart() {
        let view = List { Text("x").mark("x"); Section { Text("c").mark("c") } }.listStyle(.bordered).mark("o")
        #expect(Marks.read(view, 300, 200) == "c 7,49 8x16 | o 0,0 300x200 | x 7,5 7x16")
    }

    @Test func anEmptySectionKeepsItsGap() {
        let view = List {
            Section {}
            Section { Text("d").mark("d") } header: { Text("i").mark("i") }
        }.listStyle(.inset).mark("o")
        #expect(Marks.read(view, 300, 200) == "d 16,62 8x16 | i 16,37 4x14 | o 0,0 300x200")
    }

    @Test func aHiddenLabelLeavesTheControlAtTheStart() {
        let view = Form {
            Picker("a", selection: .constant(1)) { Text("Uno").tag(1) }.labelsHidden().mark("a")
            Toggle("a", isOn: .constant(true)).labelsHidden().mark("b")
            LabeledContent("a", value: "v").labelsHidden().mark("c")
        }.formStyle(.grouped).mark("o")
        #expect(Marks.read(view, 300, 200) == "a 30,30 57x20 | b 30,71.5 26x15 | c 30,108 7x16 | o 0,0 300x200")
    }

    @Test func aHeaderOfAFormIsSemibold() {
        let view = Form {
            Section { Text("c").mark("c") } header: { Text("Título de sección").mark("h") } footer: { Text("pie").mark("f") }
        }.formStyle(.grouped).mark("o")
        #expect(Marks.read(view, 300, 200) == "c 30,56 8x16 | f 261,92 19x16 | h 30,20 108x16 | o 0,0 300x200")
    }

    @Test func smallContentOfBothAxesIsInTheMiddle() {
        let view = ScrollView([.vertical, .horizontal]) {
            c.frame(width: 60, height: 40).mark("a")
        }.scrollIndicators(.never).mark("o")
        #expect(Marks.read(view, 200, 100) == "a 70,30 60x40 | o 0,0 200x100")
    }

    @Test func scrollMarginsMoveTheContent() {
        let view = ScrollView {
            c.frame(height: 300).mark("a")
        }.scrollIndicators(.never).contentMargins(10, for: .scrollContent).defaultScrollAnchor(.bottom).mark("o")
        #expect(Marks.read(view, 200, 100) == "a 10,-210 180x300 | o 0,0 200x100")
    }

    @Test func aScrollViewStopsBeforeTheBarBelow() {
        let view = ScrollView {
            c.frame(height: 300).mark("a")
        }.scrollIndicators(.never).defaultScrollAnchor(.bottom).safeAreaInset(edge: .bottom, spacing: 0) { c.frame(height: 20).mark("b") }.mark("o")
        #expect(Marks.read(view, 200, 100) == "a 0,-220 200x300 | b 0,80 200x20 | o 0,0 200x100")
    }

    @Test func buttonsKeepTheirRoomFromOtherControls() {
        let view = HStack {
            Button("Uno") {}.mark("a")
            Button("Dos") {}.mark("b")
            Toggle("t", isOn: .constant(true)).mark("c")
            Button("i") {}.buttonBorderShape(.circle).mark("d")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 125.5,40 41x20 | b 174.5,40 40x20 | c 222.5,42 24x16 | d 254.5,40 20x20 | o 125.5,40 149x20")
    }

    @Test func buttonsOneOnTopOfTheOtherKeepTheirRoom() {
        let view = VStack { Button("Uno") {}.mark("a"); Button("Dos") {}.mark("b"); Text("tres").mark("c") }.mark("o")
        #expect(Marks.read(view, 200, 200) == "a 79.5,65.63 41x20 | b 80,93.63 40x20 | c 88,118.37 24x16 | o 79.5,65.63 41x68.74")
    }

    @Test func aButtonOfTwoLinesHasRoomForThem() {
        let view = HStack {
            Button {} label: { Text("Uno\nDos") }.mark("a")
            Button {} label: { Text("Uno\nDos") }.controlSize(.small).mark("b")
            Button {} label: { Text("Uno\nDos") }.controlSize(.large).mark("c")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 119.5,40 51x20 | b 178.5,42 43x16 | c 229.5,36 51x28 | o 119.5,36 161x28")
    }

    @Test func aControlGroupMeasuresItsButtons() {
        let view = HStack {
            ControlGroup { Button("Largo") {}; Button("Der") {} }.fixedSize().mark("a")
            ControlGroup { Button("Izq") {}; Button("Der") {} }.fixedSize().controlSize(.small).mark("b")
            ControlGroup { Button("Izq") {}; Button("Der") {} }.fixedSize().controlSize(.large).mark("c")
        }.mark("o")
        #expect(Marks.read(view, 400, 100) == "a 90.5,40 78x20 | b 176.5,42 52x16 | c 236.5,36 73x28 | o 90.5,36 219x28")
    }

    @Test func someContainersAskForNoRoom() {
        #expect(Marks.ideal(List { Text("uno") }) == "0x0")
        #expect(Marks.ideal(HSplitView { Color.red; Color.blue }) == "0x0")
        #expect(Marks.ideal(VSplitView { Color.red; Color.blue }) == "0x0")
        #expect(Marks.ideal(NavigationSplitView { Text("uno") } detail: { Text("dos") }) == "0x0")
        #expect(Marks.ideal(NavigationStack { Text("uno").navigationTitle("Título") }) == "23x16")
        #expect(Marks.ideal(TabView { Text("Hola").tabItem { Text("Uno") } }) == "34x46")
        #expect(Marks.ideal(TextEditor(text: .constant("Hola\nque tal"))) == "0x24")
        #expect(Marks.ideal(SecureField("Clave", text: .constant(""))) == "0x21")
        #expect(Marks.ideal(ScrollView { Text("uno").frame(width: 40, height: 300) }) == "40x300")
        #expect(Marks.ideal(ScrollView([.horizontal, .vertical]) { Text("uno").frame(width: 40, height: 300) }) == "40x300")
        #expect(Marks.ideal(Table([Row(id: 1)]) { TableColumn("Uno") { Text("\($0.id)") } }) == "0x0")
        #expect(Marks.ideal(ZStack { Color.red.frame(width: 80, height: 60); Text("uno").layoutPriority(1) }) == "23x16")
        #expect(Marks.ideal(Group { Text("uno"); Text("dos"); Color.red.frame(width: 10, height: 10) }) == "23x51")
        #expect(Marks.ideal(Spacer()) == "8x8")
    }
}
#endif
