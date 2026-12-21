import Testing
import AtomicCore
import AtomicUI

final class DismissBox: @unchecked Sendable {
    var dismissed = false
}

@Suite("AtomicUIPresentationTests")
@MainActor
struct AtomicUIPresentationTests {
    @Test
    func testAlertInitialization() {
        let alert = Alert(
            title: Text("Notice"),
            message: Text("An alert happened"),
            dismissButton: .default(Text("Dismiss"))
        )
        #expect(alert.primaryButton.style == .default)
        #expect(alert.secondaryButton == nil)
    }

    @Test
    func testPresentationDetents() {
        let medium = PresentationDetent.medium
        let large = PresentationDetent.large
        let customFrac = PresentationDetent.fraction(0.3)
        let customH = PresentationDetent.height(250.0)

        #expect(medium != large)
        #expect(customFrac.id == .fraction(0.3))
        #expect(customH.id == .height(250.0))
    }

    @Test
    @MainActor
    func testDismissAction() {
        let box = DismissBox()
        let action = DismissAction {
            box.dismissed = true
        }
        action()
        #expect(box.dismissed == true)
    }

    @Test
    @MainActor
    func testViewPresentationModifiers() {
        var presented = false
        let binding = Binding<Bool>(get: { presented }, set: { presented = $0 })

        let view = Text("Main Content")
            .sheet(isPresented: binding) {
                Text("Sheet Detail")
            }
            .alert(isPresented: binding) {
                Alert(title: Text("Alert!"))
            }
            .popover(isPresented: binding) {
                Text("Popover Content")
            }
            .confirmationDialog(Text("Confirm"), isPresented: binding) {
                Button("OK") {}
            }

        _ = view
    }
}
