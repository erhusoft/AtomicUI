#if os(macOS)
import AppKit

/// An item of a menu that comes made, with the action that the window with the keyboard does.
struct _StandardItem {
    var title: String
    var action: String?
    var key = ""
    var flags: AppKit.NSEvent.ModifierFlags = .command
    var tag = 0
    var isAlternate = false
    var children: [_StandardItem]?

    static let separator = _StandardItem(title: "-")

    init(_ title: String, _ action: String? = nil, _ key: String = "", _ flags: AppKit.NSEvent.ModifierFlags = .command,
         tag: Int = 0, isAlternate: Bool = false) {
        self.title = title
        self.action = action
        self.key = key
        self.flags = flags
        self.tag = tag
        self.isAlternate = isAlternate
    }

    init(_ title: String, _ children: [_StandardItem]) {
        self.title = title
        self.children = children
    }

    private init(title: String) { self.title = title }

    /// - Parameter isTaken: Whether the app uses the keys of an item for something else.
    @MainActor func native(isTaken: (String, AppKit.NSEvent.ModifierFlags) -> Bool) -> AppKit.NSMenuItem {
        if title == "-" { return .separator() }
        let item = AppKit.NSMenuItem(title: title, action: action.map { NSSelectorFromString($0) }, keyEquivalent: "")
        if let children {
            let menu = AppKit.NSMenu(title: title)
            menu.items = children.map { $0.native(isTaken: isTaken) }
            item.submenu = menu
        }
        if !key.isEmpty, !isTaken(key, flags) {
            item.keyEquivalent = key
            item.keyEquivalentModifierMask = flags
        }
        item.tag = tag
        item.isAlternate = isAlternate
        // The font manager takes these, which is not in the chain of the window.
        if ["addFontTrait:", "modifyFont:", "orderFrontFontPanel:", "orderFrontStylesPanel:"].contains(action) {
            item.target = AppKit.NSFontManager.shared
        }
        return item
    }

    private static let submenusOfText: [_StandardItem] = [
        _StandardItem("Find", [
            _StandardItem("Find…", "performFindPanelAction:", "f", tag: 1),
            _StandardItem("Find and Replace…", "performFindPanelAction:", "f", [.command, .option], tag: 12),
            _StandardItem("Find Next", "performFindPanelAction:", "g", tag: 2),
            _StandardItem("Find Previous", "performFindPanelAction:", "g", [.command, .shift], tag: 3),
            _StandardItem("Use Selection for Find", "performFindPanelAction:", "e", tag: 7),
            _StandardItem("Jump to Selection", "centerSelectionInVisibleArea:", "j"),
        ]),
        _StandardItem("Spelling and Grammar", [
            _StandardItem("Show Spelling and Grammar", "showGuessPanel:", ":"),
            _StandardItem("Check Document Now", "checkSpelling:", ";"),
            .separator,
            _StandardItem("Check Spelling While Typing", "toggleContinuousSpellChecking:"),
            _StandardItem("Check Grammar With Spelling", "toggleGrammarChecking:"),
            _StandardItem("Correct Spelling Automatically", "toggleAutomaticSpellingCorrection:"),
        ]),
        _StandardItem("Substitutions", [
            _StandardItem("Show Substitutions", "orderFrontSubstitutionsPanel:"),
            .separator,
            _StandardItem("Smart Copy/Paste", "toggleSmartInsertDelete:"),
            _StandardItem("Smart Quotes", "toggleAutomaticQuoteSubstitution:"),
            _StandardItem("Smart Dashes", "toggleAutomaticDashSubstitution:"),
            _StandardItem("Smart Links", "toggleAutomaticLinkDetection:"),
            _StandardItem("Data Detectors", "toggleAutomaticDataDetection:"),
            _StandardItem("Text Replacement", "toggleAutomaticTextReplacement:"),
        ]),
        _StandardItem("Transformations", [
            _StandardItem("Make Upper Case", "uppercaseWord:"),
            _StandardItem("Make Lower Case", "lowercaseWord:"),
            _StandardItem("Capitalize", "capitalizeWord:"),
        ]),
        _StandardItem("Speech", [
            _StandardItem("Start Speaking", "startSpeaking:"),
            _StandardItem("Stop Speaking", "stopSpeaking:"),
        ]),
    ]

    private static let font = _StandardItem("Font", [
        _StandardItem("Show Fonts", "orderFrontFontPanel:", "t"),
        _StandardItem("Bold", "addFontTrait:", "b", tag: 2),
        _StandardItem("Italic", "addFontTrait:", "i", tag: 1),
        _StandardItem("Underline", "underline:", "u"),
        _StandardItem("Outline", "outline:"),
        _StandardItem("Styles…", "orderFrontStylesPanel:"),
        .separator,
        _StandardItem("Larger", "modifyFont:", "+", tag: 3),
        _StandardItem("Smaller", "modifyFont:", "-", tag: 4),
        .separator,
        _StandardItem("Kern", [
            _StandardItem("Use Default", "useStandardKerning:"),
            _StandardItem("Use None", "turnOffKerning:"),
            _StandardItem("Tighten", "tightenKerning:"),
            _StandardItem("Loosen", "loosenKerning:"),
        ]),
        _StandardItem("Ligature", [
            _StandardItem("Use Default", "useStandardLigatures:"),
            _StandardItem("Use None", "turnOffLigatures:"),
            _StandardItem("Use All", "useAllLigatures:"),
        ]),
        _StandardItem("Baseline", [
            _StandardItem("Use Default", "unscript:"),
            _StandardItem("Superscript", "superscript:"),
            _StandardItem("Subscript", "subscript:"),
            _StandardItem("Raise", "raiseBaseline:"),
            _StandardItem("Lower", "lowerBaseline:"),
        ]),
        .separator,
        _StandardItem("Show Colors", "orderFrontColorPanel:", "c", [.command, .shift]),
        .separator,
        _StandardItem("Copy Style", "copyFont:", "c", [.command, .option]),
        _StandardItem("Paste Style", "pasteFont:", "v", [.command, .option]),
    ])

    private static let text = _StandardItem("Text", [
        _StandardItem("Align Left", "alignLeft:", "{"),
        _StandardItem("Center", "alignCenter:", "|"),
        _StandardItem("Justify", "alignJustified:"),
        _StandardItem("Align Right", "alignRight:", "}"),
        .separator,
        _StandardItem("Writing Direction", [
            _StandardItem("Paragraph"),
            _StandardItem("Default", "makeBaseWritingDirectionNatural:"),
            _StandardItem("Left to Right", "makeBaseWritingDirectionLeftToRight:"),
            _StandardItem("Right to Left", "makeBaseWritingDirectionRightToLeft:"),
            .separator,
            _StandardItem("Selection"),
            _StandardItem("Default", "makeTextWritingDirectionNatural:"),
            _StandardItem("Left to Right", "makeTextWritingDirectionLeftToRight:"),
            _StandardItem("Right to Left", "makeTextWritingDirectionRightToLeft:"),
        ]),
        .separator,
        _StandardItem("Show Ruler", "toggleRuler:"),
        _StandardItem("Copy Ruler", "copyRuler:", "c", [.command, .control]),
        _StandardItem("Paste Ruler", "pasteRuler:", "v", [.command, .control]),
    ])

    private static let close = [
        _StandardItem("Close", "performClose:", "w"),
        _StandardItem("Close All", "closeAll:", "w", [.command, .option], isAlternate: true),
    ]

    /// What a place of the menus has.
    ///
    /// - Parameters:
    ///   - commands: The commands that the app asks for by name.
    ///   - hasFile: Whether there is a File menu. Without it, the item that closes a window goes with the others.
    ///   - hasDocuments: Whether the app opens documents.
    static func items(_ placement: CommandGroupPlacement, appName: String, commands: Set<_StandardCommands>,
                      hasFile: Bool, hasDocuments: Bool) -> [_StandardItem] {
        switch placement {
        case .appInfo: [_StandardItem("About \(appName)", "orderFrontStandardAboutPanel:")]
        case .appVisibility: [
            _StandardItem("Hide \(appName)", "hide:", "h"),
            _StandardItem("Hide Others", "hideOtherApplications:", "h", [.command, .option]),
            _StandardItem("Show All", "unhideAllApplications:"),
        ]
        case .appTermination: [_StandardItem("Quit \(appName)", "terminate:", "q")]
        case .newItem where hasDocuments: [
            _StandardItem("New", "newDocument:", "n"),
            _StandardItem("Open…", "openDocument:", "o"),
            // AppKit adds the menu of the recent ones.
        ]
        case .saveItem where hasDocuments: close + [
            _StandardItem("Save", "saveDocument:", "s"),
            _StandardItem("Save As…", "saveDocumentAs:", "s", [.command, .shift, .option]),
            _StandardItem("Duplicate", "duplicateDocument:", "s", [.command, .shift], isAlternate: true),
            _StandardItem("Rename…", "renameDocument:"),
            _StandardItem("Move To…", "moveDocument:"),
            _StandardItem("Revert To Saved", "revertDocumentToSaved:"),
        ]
        case .saveItem: hasFile ? close : []
        case .importExport where commands.contains(.importFromDevices):
            [_StandardItem("Import from iPhone or iPad", "importFromDevice:")]
        case .undoRedo: [_StandardItem("Undo", "undo:", "z"), _StandardItem("Redo", "redo:", "z", [.command, .shift])]
        case .pasteboard: [
            _StandardItem("Cut", "cut:", "x"),
            _StandardItem("Copy", "copy:", "c"),
            _StandardItem("Paste", "paste:", "v"),
            _StandardItem("Delete", "delete:"),
            _StandardItem("Select All", "selectAll:", "a"),
        ]
        case .textEditing where commands.contains(.textEditing): submenusOfText
        case .textFormatting where commands.contains(.textFormatting): [font, text]
        case .toolbar where commands.contains(.toolbar): [
            _StandardItem("Show Toolbar", "toggleToolbarShown:", "t", [.command, .option]),
            _StandardItem("Customize Toolbar…", "runToolbarCustomizationPalette:"),
        ]
        case .windowSize: (hasFile ? [] : close) + [
            _StandardItem("Minimize", "performMiniaturize:", "m"),
            _StandardItem("Zoom", "performZoom:"),
        ]
        case .windowArrangement: [_StandardItem("Bring All to Front", "arrangeInFront:")]
        case .help: [_StandardItem("\(appName) Help", "showHelp:", "?")]
        default: []
        }
    }
}
#endif
