import Testing
import AtomicCore
import AtomicUI

@Suite("AtomicUIStylesTests")
@MainActor
struct AtomicUIStylesTests {
    @Test
    @MainActor
    func testToggleStyles() {
        let toggle = Toggle("Notifications", isOn: .constant(true))
            .toggleStyle(SwitchToggleStyle())
            .toggleStyle(CheckboxToggleStyle())
            .toggleStyle(ButtonToggleStyle())
            .toggleStyle(DefaultToggleStyle())

        _ = toggle
    }

    @Test
    @MainActor
    func testProgressViewStyles() {
        let pv = ProgressView(value: 0.75)
            .progressViewStyle(LinearProgressViewStyle())
            .progressViewStyle(CircularProgressViewStyle())
            .progressViewStyle(DefaultProgressViewStyle())

        _ = pv
    }

    @Test
    @MainActor
    func testTextFieldStyles() {
        let tf = TextField("Username", text: .constant("user"))
            .textFieldStyle(PlainTextFieldStyle())
            .textFieldStyle(RoundedBorderTextFieldStyle())
            .textFieldStyle(SquareBorderTextFieldStyle())
            .textFieldStyle(DefaultTextFieldStyle())

        _ = tf
    }

    @Test
    @MainActor
    func testButtonStyles() {
        let btn = Button("Save") {}
            .buttonStyle(BorderedButtonStyle())
            .buttonStyle(BorderlessButtonStyle())
            .buttonStyle(PlainButtonStyle())
            .buttonStyle(BorderedProminentButtonStyle())
            .buttonStyle(DefaultButtonStyle())

        _ = btn
    }

    @Test
    @MainActor
    func testPickerStyles() {
        let picker = Picker("Choose", selection: .constant("A")) {
            Text("Option A")
        }
        .pickerStyle(MenuPickerStyle())
        .pickerStyle(SegmentedPickerStyle())
        .pickerStyle(RadioGroupPickerStyle())
        .pickerStyle(InlinePickerStyle())
        .pickerStyle(DefaultPickerStyle())

        _ = picker
    }
}
