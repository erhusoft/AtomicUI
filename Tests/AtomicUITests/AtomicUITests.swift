import Testing
@testable import AtomicUI

@Suite("AtomicUITests")
@MainActor
struct AtomicUITests {
    /// The package builds and links AtomicCore through the relative path dependency.
    @Test
    func linksTheCoreModule() {
        #expect(AtomicUIModule.core == "AtomicCore")
    }
}
