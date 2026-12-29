#if canImport(UniformTypeIdentifiers)
import Foundation
import Testing
import UniformTypeIdentifiers
import AtomicKit
@testable import AtomicUI

@MainActor @Suite struct FilePanelConfigurationTests {
    @Test func makePanelAppliesCommonDialogSettingsCrossPlatform() {
        let dir = URL(fileURLWithPath: "/tmp")
        var settings = FileDialogSettings()
        settings.directory = dir
        settings.confirmationLabel = "Export"

        let saveReq = FilePanel.Request(
            isSave: true,
            types: [.json],
            defaultFilename: "graph.json",
            confirmation: "Save",
            settings: settings,
            complete: { _ in }
        )
        let savePanel = FilePanel.makePanel(for: saveReq)
        #expect(savePanel.directoryURL == dir)
        #expect(savePanel.prompt == "Export")
        #expect(savePanel.canCreateDirectories == true)
        #expect(savePanel.nameFieldStringValue == "graph.json")
        #expect(savePanel.allowedContentTypes == [.json])

        let openReq = FilePanel.Request(
            isSave: false,
            types: [.folder],
            allowsMultipleSelection: true,
            confirmation: "Choose",
            settings: FileDialogSettings(),
            complete: { _ in }
        )
        let openPanel = FilePanel.makePanel(for: openReq) as? AtomicKit.NSOpenPanel
        #expect(openPanel != nil)
        #expect(openPanel?.allowsMultipleSelection == true)
        #expect(openPanel?.canChooseDirectories == true)
        #expect(openPanel?.prompt == "Choose")
    }
}
#endif
