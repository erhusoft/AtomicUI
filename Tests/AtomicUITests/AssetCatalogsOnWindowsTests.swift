#if os(Windows)
import Foundation
import Testing
import AtomicKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

/// `Color(_:bundle:)` and `Image(_:bundle:)` read an asset catalog as SwiftPM copies it on Windows, with what the Mac
/// gives for the same catalog compiled: the color in light and dark, and the image at the size of its smallest scale.
@Suite(.serialized)
@MainActor
struct AssetCatalogsOnWindowsTests {
    /// A bundle with `Brand` (a color with its own for dark), `Teal` (the teal of the system) and `Logo` (an image of
    /// 10 by 8 points, in 1x and 2x).
    private static let bundle: Bundle = {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("atomic-catalog-\(UUID().uuidString)")
        let catalog = root.appendingPathComponent("Assets.xcassets")
        func write(_ path: String, _ data: Data) {
            let url = catalog.appendingPathComponent(path)
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url)
        }
        func json(_ text: String) -> Data { Data(text.utf8) }
        write("Contents.json", json(#"{"info":{"author":"xcode","version":1}}"#))
        write("Brand.colorset/Contents.json", json(#"""
            {"colors":[{"color":{"color-space":"srgb","components":{"red":"0xCC","green":"0x66","blue":"0x33","alpha":"1.000"}},"idiom":"universal"},
            {"appearances":[{"appearance":"luminosity","value":"dark"}],"color":{"color-space":"srgb","components":{"red":"0.200","green":"0.400","blue":"0.800","alpha":"0.500"}},"idiom":"universal"}],
            "info":{"author":"xcode","version":1}}
            """#))
        write("Teal.colorset/Contents.json", json(#"""
            {"colors":[{"color":{"platform":"osx","reference":"systemTealColor"},"idiom":"universal"}],"info":{"author":"xcode","version":1}}
            """#))
        write("Logo.imageset/Contents.json", json(#"""
            {"images":[{"filename":"a.png","idiom":"universal","scale":"1x"},{"filename":"a@2x.png","idiom":"universal","scale":"2x"},
            {"idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1}}
            """#))
        write("Logo.imageset/a.png", Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAoAAAAICAYAAADA+m62AAAAAXNSR0IArs4c6QAAAERlWElmTU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAACqADAAQAAAABAAAACAAAAABBuOuVAAAAF0lEQVQYGWP8z8AARIQBE2ElEBUjUyEAlBsCDkzTVDEAAAAASUVORK5CYII=")!)
        write("Logo.imageset/a@2x.png", Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAABQAAAAQCAYAAAAWGF8bAAAAAXNSR0IArs4c6QAAAERlWElmTU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAFKADAAQAAAABAAAAEAAAAABHXVY9AAAAJklEQVQ4EWNkYPj/n4GKgImKZoGNGjWQ8hAdDcPRMCQjBEZgsgEAZY0CHuzaK80AAAAASUVORK5CYII=")!)
        return Bundle(path: root.path)!
    }()

    private func resolved(_ color: Color, dark: Bool) -> [Double] {
        var environment = EnvironmentValues()
        environment.colorScheme = dark ? .dark : .light
        let found = color.resolve(in: environment)
        return [Double(found.red), Double(found.green), Double(found.blue), Double(found.opacity)]
    }

    private func near(_ found: [Double], _ expected: [Double]) -> Bool {
        zip(found, expected).allSatisfy { abs($0 - $1) < 0.002 }
    }

    @Test func aColorOfTheCatalogHasItsLightAndDark() {
        let brand = Color("Brand", bundle: Self.bundle)
        #expect(near(resolved(brand, dark: false), [0.8, 0.4, 0.2, 1]), "\(resolved(brand, dark: false))")
        #expect(near(resolved(brand, dark: true), [0.2, 0.4, 0.8, 0.5]), "\(resolved(brand, dark: true))")
    }

    @Test func aColorOfTheSystemIsThatOfTheSystem() {
        let teal = Color("Teal", bundle: Self.bundle)
        #expect(resolved(teal, dark: false) == resolved(.teal, dark: false))
        #expect(resolved(teal, dark: true) == resolved(.teal, dark: true))
    }

    @Test func aMissingColorIsClear() {
        #expect(resolved(Color("Missing", bundle: Self.bundle), dark: false)[3] == 0)
    }

    @Test func anImageOfTheCatalogHasThePointsOfItsSmallestScale() {
        let hosting = NSHostingView(rootView: Image("Logo", bundle: Self.bundle))
        #expect(hosting.fittingSize == NSSize(width: 10, height: 8))
    }

    @Test func aResourceOfTheCatalogIsFound() {
        let hosting = NSHostingView(rootView: Image(ImageResource(name: "Logo", bundle: Self.bundle)))
        #expect(hosting.fittingSize == NSSize(width: 10, height: 8))
        let brand = Color(ColorResource(name: "Brand", bundle: Self.bundle))
        #expect(near(resolved(brand, dark: true), [0.2, 0.4, 0.8, 0.5]))
    }
}
#endif
