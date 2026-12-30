import Testing
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor
private func items(_ hosting: NSHostingView<some View>) -> [DisplayListItem] {
    guard let output = hosting.currentDisplayListOutput,
          let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items
}

@MainActor
private func texts(_ hosting: NSHostingView<some View>) -> [String] {
    items(hosting).compactMap {
        if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { return string } else { return nil }
    }
}

@Suite(.serialized) @MainActor
 struct GeometryReaderSizeTests {
    @MainActor
    @Test func theProxyHasTheSizeTheReaderIsGiven() {
        let hosting = NSHostingView(rootView: GeometryReader { proxy in
            Text("\(Int(proxy.size.width))x\(Int(proxy.size.height))")
        }.frame(width: 240, height: 90))
        hosting.frame = NSRect(x: 0, y: 0, width: 240, height: 90)
        hosting.layout()
        hosting.layout()
        #expect(texts(hosting) == ["240x90"])
    }

    @MainActor
    @Test func aBarInsideAZStackFillsItsFraction() {
        let hosting = NSHostingView(rootView: ZStack(alignment: .leading) {
            Color.gray.frame(height: 4)
            GeometryReader { proxy in
                Color(red: 0, green: 0, blue: 1).frame(width: proxy.size.width * 0.5, height: 4)
            }
            .frame(height: 4)
        }.frame(width: 200))
        hosting.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        hosting.layout()
        hosting.layout()
        let blue = items(hosting).first {
            if case let .fillRect(r, g, b, _)? = $0.content { return r == 0 && g == 0 && b == 1 }
            return false
        }
        #expect(blue?.size.width == 100)
    }

    @MainActor
    @Test func theContentFollowsANewSize() {
        let hosting = NSHostingView(rootView: GeometryReader { proxy in
            Text("\(Int(proxy.size.width))")
        })
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 100)
        hosting.layout(); hosting.layout()
        #expect(texts(hosting) == ["300"])
        hosting.frame = NSRect(x: 0, y: 0, width: 180, height: 100)
        hosting.layout(); hosting.layout()
        #expect(texts(hosting) == ["180"])
    }
}
