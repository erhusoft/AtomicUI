import Testing
import Foundation
import AtomicCore
import AtomicUI

@Suite("AtomicUIDataFlowTests")
@MainActor
struct AtomicUIDataFlowTests {
    @Test
    @MainActor
    func testAppStorageReadWrite() {
        let testDefaults = UserDefaults(suiteName: "test.appstorage")!
        testDefaults.removeObject(forKey: "greeting")

        struct AppStorageTestView: View {
            @AppStorage("greeting", store: UserDefaults(suiteName: "test.appstorage")!)
            var greeting: String = "Hello"

            var body: some View {
                Text(greeting)
            }
        }

        let view = AppStorageTestView()
        #expect(view.greeting == "Hello")

        view.greeting = "Hola"
        #expect(view.greeting == "Hola")
        #expect(testDefaults.string(forKey: "greeting") == "Hola")
    }

    @Test
    @MainActor
    func testSceneStorageReadWrite() {
        struct SceneStorageTestView: View {
            @SceneStorage("tabIndex")
            var tabIndex: Int = 1

            var body: some View {
                Text("\(tabIndex)")
            }
        }

        let view = SceneStorageTestView()
        #expect(view.tabIndex == 1)

        view.tabIndex = 3
        #expect(view.tabIndex == 3)
    }

    @Test
    @MainActor
    func testFocusStateAndModifiers() {
        struct FocusTestView: View {
            @FocusState var isFocused: Bool
            @FocusState var field: String?

            var body: some View {
                VStack {
                    TextField("Name", text: .constant(""))
                        .focused($isFocused)
                    TextField("Email", text: .constant(""))
                        .focused($field, equals: "email")
                }
            }
        }

        let view = FocusTestView()
        #expect(view.isFocused == false)
        view.isFocused = true
        #expect(view.isFocused == true)

        #expect(view.field == nil)
        view.field = "email"
        #expect(view.field == "email")
    }
}
