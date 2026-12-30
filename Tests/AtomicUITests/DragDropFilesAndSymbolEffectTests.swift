#if canImport(AppKit)
import Testing
import AtomicGraph
import AppKit
import UniformTypeIdentifiers
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private let red = Color(red: 1, green: 0, blue: 0)
private let blue = Color(red: 0, green: 0, blue: 1)

@MainActor
private struct Mounted<V: View> {
    let window: NSWindow
    let hosting: NSHostingView<V>

    init(_ view: V, width: Double = 300, height: Double = 200) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                          styleMask: [.titled], backing: .buffered, defer: true)
        hosting = NSHostingView(rootView: view)
        // The window keeps its size, as the clicks are at places of it.
        hosting.sizingOptions = []
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
    }

    var items: [DisplayListItem] {
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    func text(_ prefix: String) -> String? {
        for item in items {
            if case let .text(string, _, _, _, _, _, _, _, _)? = item.content, string.hasPrefix(prefix) { return string }
        }
        return nil
    }

    private func mouse(_ type: NSEvent.EventType, _ x: Double, _ y: Double) {
        let event = NSEvent.mouseEvent(
            with: type, location: hosting.convert(NSPoint(x: x, y: y), to: nil), modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        switch type {
        case .leftMouseDown: hosting.mouseDown(with: event)
        case .leftMouseDragged: hosting.mouseDragged(with: event)
        default: hosting.mouseUp(with: event)
        }
    }

    /// Presses at the first point, moves through the others and releases at the last, unless `releasing` is false.
    func drag(_ points: [(Double, Double)], releasing: Bool = true) {
        mouse(.leftMouseDown, points[0].0, points[0].1)
        for point in points.dropFirst() { mouse(.leftMouseDragged, point.0, point.1) }
        if releasing { mouse(.leftMouseUp, points[points.count - 1].0, points[points.count - 1].1) }
        hosting.layout()
    }

    func release(_ x: Double, _ y: Double) {
        mouse(.leftMouseUp, x, y)
        hosting.layout()
    }

    func click(_ x: Double, _ y: Double) {
        mouse(.leftMouseDown, x, y)
        mouse(.leftMouseUp, x, y)
        hosting.layout()
    }

    /// Waits for work the main actor runs later, such as loading dropped items.
    func settle() async {
        for _ in 0..<20 {
            try? await Task.sleep(nanoseconds: 10_000_000)
            hosting.layout()
        }
    }
}

// MARK: - Drag and drop

private struct Cards: View {
    @State var dropped: [String] = []
    @State var targeted = false
    @State var location = CGPoint.zero

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            red.frame(width: 100, height: 40).draggable("card")
            blue.frame(width: 100, height: 40)
                .dropDestination(for: String.self) { items, point in
                    dropped += items
                    location = point
                    return true
                } isTargeted: { targeted = $0 }
            Text("dropped \(dropped.joined(separator: ",")) at \(Int(location.x)),\(Int(location.y))")
            Text(targeted ? "over" : "away")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct Providers: View {
    @State var received = "nothing"
    @State var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            red.frame(width: 100, height: 40).onDrag { NSItemProvider(object: "photo" as NSString) }
            blue.frame(width: 100, height: 40)
                .onDrop(of: [.plainText], isTargeted: $targeted) { providers in
                    nonisolated(unsafe) let received = $received
                    _ = providers.first?.loadTransferable(type: String.self) { result in
                        let text = (try? result.get()) ?? "failed"
                        DispatchQueue.main.async { received.wrappedValue = text }
                    }
                    return true
                }
            Text("received \(received)")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private final class Delegate: DropDelegate {
    var log: [String] = []

    func dropEntered(info: DropInfo) { log.append("entered") }
    func dropExited(info: DropInfo) { log.append("exited") }
    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [.plainText]) }

    func performDrop(info: DropInfo) -> Bool {
        log.append("dropped \(info.itemProviders(for: [.plainText]).count) at \(Int(info.location.y))")
        return true
    }
}

private final class DropLog {
    var events: [String] = []
}

/// A view that draws what its delegate, a value, tells it.
private struct Followed: View {
    let log: DropLog
    var refuses = false
    var isButton = false
    @State var place = "away"

    @ViewBuilder private var source: some View {
        if isButton { Button("card") { log.events.append("pressed") } } else { red }
    }

    struct Delegate: DropDelegate {
        let log: DropLog
        let refuses: Bool
        @Binding var place: String

        func validateDrop(info: DropInfo) -> Bool { !refuses }
        func dropEntered(info: DropInfo) { log.events.append("entered") }
        func dropUpdated(info: DropInfo) -> DropProposal? {
            place = "at \(Int(info.location.y))"
            return DropProposal(operation: .copy)
        }
        func dropExited(info: DropInfo) {
            log.events.append("exited")
            place = "away"
        }
        func performDrop(info: DropInfo) -> Bool {
            log.events.append("dropped")
            return true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            source.frame(width: 100, height: 40)
                .onDrag { NSItemProvider(object: "card" as NSString) }
            blue.frame(width: 100, height: 40)
                .onDrop(of: [.plainText], delegate: Delegate(log: log, refuses: refuses, place: $place))
            Text("place \(place)")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@MainActor
@Suite(.serialized)
struct DragAndDropTests {
    @Test func aDropDelegateThatRedrawsItsViewEntersOnceAndHearsTheDragLeave() {
        let log = DropLog()
        let view = Mounted(Followed(log: log))
        view.drag([(50, 20), (50, 50), (50, 60)], releasing: false)
        #expect(view.text("place") == "place at 20")
        view.drag([(50, 20), (50, 50), (50, 60), (250, 190)])
        #expect(log.events == ["entered", "exited", "entered", "exited"])
        #expect(view.text("place") == "place away")
    }

    @Test func aDropDelegateThatDoesNotWantTheDragHearsNoMoreOfIt() {
        let log = DropLog()
        let view = Mounted(Followed(log: log, refuses: true))
        view.drag([(50, 20), (50, 50), (50, 60)])
        #expect(log.events.isEmpty)
        #expect(view.text("place") == "place away")
    }

    @Test func aButtonThatCouldBeDraggedIsOnlyPressed() {
        let log = DropLog()
        let view = Mounted(Followed(log: log, isButton: true))
        view.click(50, 20)
        #expect(log.events == ["pressed"])
        view.drag([(50, 20), (50, 50), (50, 60)])
        #expect(log.events == ["pressed"])
    }

    /// Drags of the system, as the views begin them.
    @MainActor private final class Drags {
        var items: [NSDraggingItem] = [], carrier: _DragCarrier?
        func hear<V: View>(_ view: Mounted<V>) {
            view.hosting.startDrag = { [weak self] items, _, carrier in
                self?.items += items
                self?.carrier = carrier
            }
        }
        var picture: (frame: NSRect, color: NSColor?)? {
            guard let part = items.last?.imageComponents?.first, let image = part.contents as? NSImage,
                  let pixels = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
            return (part.frame, NSBitmapImageRep(cgImage: pixels).colorAt(x: pixels.width / 2, y: pixels.height / 2))
        }
    }

    @Test func theViewFollowsThePointer() throws {
        let view = Mounted(red.frame(width: 100, height: 40).draggable("card").opacity(0.5).padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)), drags = Drags()
        drags.hear(view)
        view.drag([(30, 30), (31, 30)])
        #expect(drags.items.first?.draggingFrame == NSRect(x: 20, y: 20, width: 100, height: 40))
        let picture = try #require(drags.picture), color = try #require(picture.color)
        #expect(picture.frame == NSRect(x: 0, y: 0, width: 100, height: 40))
        #expect(color.redComponent > 0.9 && color.blueComponent < 0.2 && color.alphaComponent == 1)
    }

    @Test func aPreviewFollowsThePointerFromTheMiddleOfTheView() throws {
        let view = Mounted(red.frame(width: 100, height: 40).draggable("card") { blue.frame(width: 60, height: 20) }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)), drags = Drags()
        drags.hear(view)
        view.drag([(5, 5), (6, 5)])
        let picture = try #require(drags.picture), color = try #require(picture.color)
        #expect(picture.frame == NSRect(x: 20, y: 10, width: 60, height: 20))
        #expect(color.blueComponent > 0.9 && color.redComponent < 0.2)
    }

    @Test func otherAppsReadWhatIsDragged() throws {
        let view = Mounted(Cards()), drags = Drags()
        drags.hear(view)
        view.drag([(10, 10), (10, 30)])
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        #expect(pasteboard.writeObjects([try #require(drags.items.first?.item as? NSPasteboardItem)]))
        #expect(pasteboard.data(forType: .init("public.utf8-plain-text")).map { String(decoding: $0, as: UTF8.self) } == "card")
        #expect(drags.carrier?.payload.items.first as? String == "card")
    }

    @Test func aProviderIsDraggedOnlyFromAList() {
        let alone = Mounted(red.frame(width: 100, height: 40).itemProvider { NSItemProvider(object: "p" as NSString) }), drags = Drags()
        drags.hear(alone)
        alone.drag([(150, 100), (150, 120)])
        #expect(drags.items.isEmpty)
        let list = Mounted(List { red.frame(width: 100, height: 16).itemProvider { NSItemProvider(object: "p" as NSString) } })
        drags.hear(list)
        list.drag([(40, 22), (40, 40)])
        #expect(drags.items.count == 1)
    }

    private struct Words: View {
        @State var chosen: Set<Int> = [1, 2]
        @State var moved = "nothing"
        var count = 4
        var body: some View {
            VStack(spacing: 0) {
                List(selection: $chosen) {
                    ForEach(0..<count) { i in Text("row \(i)").draggable("r\(i)").moveDisabled(i == 2) }
                        .onMove { moved = "\(Array($0)) to \($1)" }
                }
                Text("chosen \(chosen.sorted().map(String.init).joined(separator: ","))")
                Text("moved \(moved)")
            }
        }
    }

    @Test func theSelectedRowsAreDraggedTogether() {
        let view = Mounted(Words()), drags = Drags()
        drags.hear(view)
        view.drag([(150, 45), (150, 48)], releasing: false)
        #expect(drags.items.isEmpty)
        view.drag([(150, 45), (150, 49)])
        #expect(drags.items.map(\.draggingFrame.minY) == [34, 58])
        #expect(drags.items.allSatisfy { $0.draggingFrame.minX == 16 && $0.draggingFrame.height == 24 })
        #expect(drags.carrier?.payload.items.compactMap { $0 as? String } == ["r1", "r2"])
        #expect(view.text("chosen") == "chosen 1,2")
    }

    @Test func aRowThatIsNotSelectedIsDraggedAlone() {
        let view = Mounted(Words()), drags = Drags()
        drags.hear(view)
        view.drag([(150, 20), (155, 20)])
        #expect(drags.items.count == 1)
        #expect(drags.carrier?.payload.items.compactMap { $0 as? String } == ["r0"])
        #expect(view.text("chosen") == "chosen 1,2")
    }

    @Test func aSelectedRowThatIsNotOnTheScreenIsDraggedToo() {
        let view = Mounted(Words(chosen: [1, 180], count: 200)), drags = Drags()
        drags.hear(view)
        view.drag([(150, 45), (150, 50)])
        #expect(drags.carrier?.payload.items.compactMap { $0 as? String } == ["r1", "r180"])
        #expect(drags.items.last?.imageComponents?.isEmpty != false)
    }

    @Test func aRowThatCanBeDraggedIsStillChosenByAClick() {
        let view = Mounted(Words())
        view.drag([(30, 22)])
        #expect(view.text("chosen") == "chosen 0")
        view.drag([(150, 94)])
        #expect(view.text("chosen") == "chosen 3")
    }

    @Test func rowsOfATableAreDragged() {
        struct Item: Identifiable { let id: Int }
        struct Items: View {
            @State var chosen: Set<Int> = [0, 1]
            var body: some View {
                Table(of: Item.self, selection: $chosen) {
                    TableColumn("a") { Text("row \($0.id)") }
                    TableColumn("b") { Text("b \($0.id)") }
                } rows: {
                    ForEach(0..<3) { i in TableRow(Item(id: i)).draggable("t\(i)") }
                }
                .overlay(alignment: .bottom) { Text("chosen \(chosen.sorted().map(String.init).joined(separator: ","))") }
            }
        }
        let view = Mounted(Items()), drags = Drags()
        drags.hear(view)
        view.drag([(30, 45), (30, 50)])
        #expect(drags.carrier?.payload.items.compactMap { $0 as? String } == ["t0", "t1"])
        #expect(drags.items.count == 2)
        view.drag([(30, 93)])
        #expect(view.text("chosen") == "chosen 2")
    }

    @Test func aDraggableValueDropsOnADestinationForItsType() {
        let view = Mounted(Cards())
        view.drag([(10, 10), (10, 30), (20, 60)], releasing: false)
        #expect(view.text("over") != nil)
        view.release(30, 65)
        #expect(view.text("dropped") == "dropped card at 30,25")
        #expect(view.text("away") != nil)
    }

    @Test func aDestinationForAnotherTypeTakesNothing() {
        struct Numbers: View {
            @State var got = "none"
            var body: some View {
                VStack(spacing: 0) {
                    red.frame(width: 100, height: 40).draggable("card")
                    blue.frame(width: 100, height: 40)
                        .dropDestination(for: URL.self) { items, _ in
                            got = "\(items.count)"
                            return true
                        }
                    Text("got \(got)")
                }
            }
        }
        let view = Mounted(Numbers())
        view.drag([(110, 30), (110, 80), (110, 85)])
        #expect(view.text("got") == "got none")
    }

    @Test func onDropGetsTheProvidersOfAnOnDragSource() async {
        let view = Mounted(Providers())
        view.drag([(10, 10), (10, 30), (20, 60)])
        await view.settle()
        #expect(view.text("received") == "received photo")
    }

    @Test func aDropDelegateHearsTheDrag() {
        let delegate = Delegate()
        let view = Mounted(VStack(spacing: 0) {
            red.frame(width: 100, height: 40).draggable("card")
            blue.frame(width: 100, height: 40).onDrop(of: [.plainText], delegate: delegate)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
        view.drag([(10, 10), (10, 30), (20, 60), (20, 62)])
        #expect(delegate.log == ["entered", "dropped 1 at 22", "exited"])
    }

    @Test func aDropFromAnotherAppReachesTheDestination() async {
        let view = Mounted(Cards())
        #expect(view.hosting.registeredDraggedTypes.contains(.string))
        let provider = NSItemProvider(object: "outside" as NSString)
        let payload = _DragPayload(items: [provider])
        #expect(view.hosting.graphHost?.send(drag: .dropped(payload, LayoutPoint(x: 5, y: 45))) == true)
        await view.settle()
        #expect(view.text("dropped") == "dropped outside at 5,5")
    }
}

// MARK: - Files

private struct TextFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private struct Importer: View {
    @State var open = false
    @State var result = "none"
    let multiple: Bool

    var body: some View {
        VStack(spacing: 0) {
            red.frame(width: 100, height: 40).onTapGesture { open = true }
            Text("result \(result) \(open)")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(ImporterModifier(open: $open, result: $result, multiple: multiple))
    }
}

private struct ImporterModifier: ViewModifier {
    @Binding var open: Bool
    @Binding var result: String
    let multiple: Bool

    func body(content: Content) -> some View {
        if multiple {
            content.fileImporter(isPresented: $open, allowedContentTypes: [.plainText], allowsMultipleSelection: true) {
                result = (try? $0.get().map(\.lastPathComponent).joined(separator: ",")) ?? "error"
            }
        } else {
            content.fileImporter(isPresented: $open, allowedContentTypes: [.plainText, .json]) {
                switch $0 {
                case let .success(url): result = url.lastPathComponent
                case .failure: result = "cancelled"
                }
            }
        }
    }
}

@MainActor
@Suite(.serialized)
struct FilePanelTests {
    @Test func fileImporterOpensAPanelAndHandsBackTheChosenFile() async {
        var requests: [FilePanel.Request] = []
        FilePanel.present = { requests.append($0) }
        defer { FilePanel.present = FilePanel.presentNative }
        let view = Mounted(Importer(multiple: false))
        view.click(10, 10)
        await view.settle()
        #expect(requests.count == 1)
        #expect(requests.first?.types == [.plainText, .json])
        #expect(requests.first?.allowsMultipleSelection == false)
        #expect(requests.first?.isSave == false)
        requests.first?.complete([URL(fileURLWithPath: "/tmp/notes.txt")])
        await view.settle()
        #expect(view.text("result") == "result notes.txt false")
    }

    @Test func cancellingTheImporterOnlyHidesIt() async {
        var requests: [FilePanel.Request] = []
        FilePanel.present = { requests.append($0) }
        defer { FilePanel.present = FilePanel.presentNative }
        let view = Mounted(Importer(multiple: false))
        view.click(10, 10)
        await view.settle()
        requests.first?.complete(nil)
        await view.settle()
        #expect(view.text("result") == "result none false")
    }

    @Test func fileImporterCanChooseSeveralFiles() async {
        var requests: [FilePanel.Request] = []
        FilePanel.present = { requests.append($0) }
        defer { FilePanel.present = FilePanel.presentNative }
        let view = Mounted(Importer(multiple: true))
        view.click(10, 10)
        await view.settle()
        #expect(requests.first?.allowsMultipleSelection == true)
        requests.first?.complete([URL(fileURLWithPath: "/tmp/a.txt"), URL(fileURLWithPath: "/tmp/b.txt")])
        await view.settle()
        #expect(view.text("result") == "result a.txt,b.txt false")
    }

    @Test func fileExporterWritesTheDocumentWhereTheUserChose() async throws {
        struct Exporter: View {
            @State var open = true
            @State var result = "none"
            var body: some View {
                Text("result \(result)")
                    .fileExporter(isPresented: $open, document: TextFile(text: "hello"), contentType: .plainText,
                                  defaultFilename: "greeting") {
                        result = (try? $0.get().lastPathComponent) ?? "error"
                    }
            }
        }
        var requests: [FilePanel.Request] = []
        FilePanel.present = { requests.append($0) }
        defer { FilePanel.present = FilePanel.presentNative }
        let view = Mounted(Exporter())
        await view.settle()
        #expect(requests.count == 1)
        #expect(requests.first?.isSave == true)
        #expect(requests.first?.defaultFilename == "greeting")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("greeting.txt")
        requests.first?.complete([url])
        await view.settle()
        #expect(view.text("result") == "result greeting.txt")
        #expect(try String(contentsOf: url, encoding: .utf8) == "hello")
    }
}

// MARK: - Symbol effects

@MainActor
private func opacity(of view: Mounted<some View>) -> Double? {
    view.items.lazy.compactMap { item -> Double? in
        if case let .beginOpacity(value)? = item.content { return value } else { return nil }
    }.first
}

@MainActor
@Suite(.serialized)
struct SymbolEffectTests {
    @Test func effectsAndOptionsAreReadFromSymbols() {
        #expect(SymbolEffectSettings(.repeat(3)).repeatCount == 3)
        #expect(SymbolEffectSettings(.nonRepeating).repeatCount == 1)
        #expect(SymbolEffectSettings(.default).repeatCount == nil)
        #expect(SymbolEffectSettings(.default.speed(2)).speed == 2)
        #expect(SymbolMotion(BounceSymbolEffect.bounce.down)?.kind == .scale(0.85))
        #expect(SymbolMotion(BounceSymbolEffect.bounce.up)?.kind == .scale(1.2))
        #expect(SymbolMotion(RotateSymbolEffect.rotate.counterClockwise)?.kind == .turn(-360))
        #expect(SymbolMotion(PulseSymbolEffect.pulse)?.kind == .fade(0.35))
    }

    @Test func anActivePulseFadesTheSymbolInAndOut() async {
        struct Pulsing: View {
            @State var on = true
            var body: some View {
                Image(systemName: "star").symbolEffect(.pulse, isActive: on)
            }
        }
        let view = Mounted(Pulsing())
        var seen: Set<Int> = []
        for _ in 0..<80 {
            try? await Task.sleep(nanoseconds: 20_000_000)
            view.hosting.layout()
            if let value = opacity(of: view) { seen.insert(Int((value * 10).rounded())) }
        }
        #expect(seen.contains { $0 <= 6 })
        #expect(seen.contains { $0 >= 9 })
    }

    @Test func anInactiveEffectLeavesTheSymbolAlone() async {
        let view = Mounted(Image(systemName: "star").symbolEffect(.pulse, isActive: false))
        await view.settle()
        #expect(opacity(of: view) == nil || opacity(of: view) == 1)
    }

    @Test func aBounceRunsEachTimeTheValueChanges() async {
        struct Bouncing: View {
            @State var count = 0
            var body: some View {
                VStack {
                    Image(systemName: "star").font(.system(size: 20)).symbolEffect(.bounce, value: count)
                    red.frame(width: 40, height: 40).onTapGesture { count += 1 }
                }
            }
        }
        let view = Mounted(Bouncing())
        await view.settle()
        let rest = scaleEffect(view)
        #expect(rest == nil || rest == 1)
        view.click(150, 120)
        var largest = 1.0
        for _ in 0..<40 {
            try? await Task.sleep(nanoseconds: 10_000_000)
            view.hosting.layout()
            largest = max(largest, scaleEffect(view) ?? 1)
        }
        #expect(largest > 1.05)
        try? await Task.sleep(nanoseconds: 600_000_000)
        view.hosting.layout()
        #expect((scaleEffect(view) ?? 1) == 1)
    }

    @Test func appearAndDisappearHideTheSymbolWhileActive() async {
        let view = Mounted(Image(systemName: "star").symbolEffect(.disappear, isActive: true))
        try? await Task.sleep(nanoseconds: 500_000_000)
        view.hosting.layout()
        #expect(opacity(of: view) == 0)
    }

    @Test func symbolEffectsRemovedTurnsThemOff() async {
        let view = Mounted(Image(systemName: "star").symbolEffect(.disappear, isActive: true).symbolEffectsRemoved())
        try? await Task.sleep(nanoseconds: 500_000_000)
        view.hosting.layout()
        #expect(opacity(of: view) == nil || opacity(of: view) == 1)
    }
}

/// The scale the nearest scale effect gives, if any.
@MainActor
private func scaleEffect(_ view: Mounted<some View>) -> Double? {
    view.items.lazy.compactMap { item -> Double? in
        if case let .beginTransform(transform)? = item.content { return transform.scaleX } else { return nil }
    }.first
}
#endif
