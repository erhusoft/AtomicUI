import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Commands System Tests")
@MainActor
struct CommandsSystemTests {

    // 1. CommandGroupPlacement
    @Test("CommandGroupPlacement standard placements")
    func commandGroupPlacementBasics() {
        let appInfo = CommandGroupPlacement.appInfo
        let appSettings = CommandGroupPlacement.appSettings
        let appTermination = CommandGroupPlacement.appTermination
        let newItem = CommandGroupPlacement.newItem
        let saveItem = CommandGroupPlacement.saveItem
        let printItem = CommandGroupPlacement.printItem
        let undoRedo = CommandGroupPlacement.undoRedo
        let pasteboard = CommandGroupPlacement.pasteboard
        let windowArrangement = CommandGroupPlacement.windowArrangement
        let help = CommandGroupPlacement.help

        #expect(appInfo != appSettings)
        #expect(newItem != saveItem)
        #expect(undoRedo != pasteboard)
        #expect(windowArrangement != help)
    }

    // 2. CommandGroup
    @Test("CommandGroup creation and properties")
    func commandGroupBasics() {
        let group = CommandGroup(replacing: .newItem) {
            Button("New Doc") {}
        }
        #expect(group.placement == .newItem)
        #expect(group.behavior == .replacing)
    }

    // 3. CommandMenu
    @Test("CommandMenu creation and properties")
    func commandMenuBasics() {
        let menu = CommandMenu("File") {
            Button("Open") {}
            Button("Save") {}
        }
        #expect(menu.name == Text("File"))
    }

    // 4. EmptyCommands
    @Test("EmptyCommands basics")
    func emptyCommandsBasics() {
        let empty = EmptyCommands()
        #expect(type(of: empty.body) == EmptyCommands.self)
    }

    // 5. Built-in Standard Commands
    @Test("Standard system commands structs")
    func standardSystemCommandsBasics() {
        let sidebar = SidebarCommands()
        let inspector = InspectorCommands()
        let toolbar = ToolbarCommands()
        let textEditing = TextEditingCommands()
        let textFormatting = TextFormattingCommands()
        let importDevices = ImportFromDevicesCommands()

        #expect(type(of: sidebar.body) == EmptyCommands.self)
        #expect(type(of: inspector.body) == EmptyCommands.self)
        #expect(type(of: toolbar.body) == EmptyCommands.self)
        #expect(type(of: textEditing.body) == EmptyCommands.self)
        #expect(type(of: textFormatting.body) == EmptyCommands.self)
        #expect(type(of: importDevices.body) == EmptyCommands.self)
    }

    // 6. Custom Commands implementation and CommandsBuilder
    struct MyCustomCommands: Commands {
        var body: some Commands {
            CommandMenu("Custom") {
                Button("Action 1") {}
            }
            SidebarCommands()
        }
    }

    @Test("Custom Commands conformance with CommandsBuilder")
    func customCommandsConformance() {
        let custom = MyCustomCommands()
        #expect(custom.body != nil)
    }

    // 7. _CommandsInputs & _CommandsOutputs
    @Test("Internal commands inputs and outputs")
    func internalCommandsPipeline() {
        let inputs = _CommandsInputs()
        var outputs = _CommandsOutputs()
        #expect(outputs.isEmpty)
        outputs.append(CommandGroup(replacing: .newItem) { Button("Test") {} })
        #expect(!outputs.isEmpty)
    }
}
