#if os(macOS)
import AppKit
import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Controls: View {
    @State private var on = true
    @State private var choice = 1
    @State private var amount = 0.5
    @State private var count = 2
    @State private var date = Date(timeIntervalSince1970: 0)
    @State private var bold = false

    var body: some View {
        VStack {
            Toggle("Toggle label", isOn: $on)
            Picker("Picker label", selection: $choice) {
                Text("Apple").tag(1)
                Text("Pear").tag(2)
            }
            Slider(value: $amount) { Text("Slider label") }
            Stepper("Stepper label", value: $count)
            DatePicker("Date label", selection: $date, displayedComponents: .date)
            Toggle("Bold button", isOn: $bold).toggleStyle(ButtonToggleStyle())
        }
    }
}

@MainActor @Suite(.serialized) struct LabelsHiddenTests {
    private let labels = ["Toggle label", "Picker label", "Slider label", "Stepper label", "Date label"]

    @Test func controlsShowTheirLabelsByDefault() {
        let strings = Screen(Controls(), width: 400, height: 400).strings
        for label in labels { #expect(strings.contains(label), "\(label)") }
    }

    @Test func labelsHiddenHidesTheLabelsButKeepsTheControls() {
        let strings = Screen(Controls().labelsHidden(), width: 400, height: 400).strings
        for label in labels { #expect(!strings.contains(label), "\(label)") }
        // What the controls show stays: the chosen option, and the text of a toggle drawn as a button.
        #expect(strings.contains("Apple"))
        #expect(strings.contains("Bold button"))
    }
}
#endif
