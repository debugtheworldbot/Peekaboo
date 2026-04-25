import Cocoa

struct PreviewKeyboardShortcut {
    enum Action: Equatable {
        case showFind
        case findNext
        case findPrevious
        case closeFind
    }

    enum KeyCode {
        static let f: UInt16 = 3
        static let g: UInt16 = 5
        static let escape: UInt16 = 53
    }

    let keyCode: UInt16
    let charactersIgnoringModifiers: String?
    let modifierFlags: NSEvent.ModifierFlags

    init(keyCode: UInt16, charactersIgnoringModifiers: String?, modifierFlags: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.charactersIgnoringModifiers = charactersIgnoringModifiers
        self.modifierFlags = modifierFlags
    }

    init(event: NSEvent) {
        self.init(
            keyCode: event.keyCode,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers,
            modifierFlags: event.modifierFlags
        )
    }

    var action: Action? {
        action(searchIsVisible: false)
    }

    func action(searchIsVisible: Bool) -> Action? {
        if matches(keyCode: KeyCode.f, character: "f"), significantModifiers == .command {
            return .showFind
        }

        if matches(keyCode: KeyCode.g, character: "g") {
            if significantModifiers == .command {
                return .findNext
            }
            if significantModifiers == [.command, .shift] {
                return .findPrevious
            }
        }

        if keyCode == KeyCode.escape {
            return searchIsVisible ? .closeFind : nil
        }

        return nil
    }

    private var significantModifiers: NSEvent.ModifierFlags {
        modifierFlags.intersection([.command, .shift, .option, .control])
    }

    private func matches(keyCode expectedKeyCode: UInt16, character expectedCharacter: String) -> Bool {
        if let characters = charactersIgnoringModifiers?.lowercased(), !characters.isEmpty {
            return characters == expectedCharacter
        }
        return keyCode == expectedKeyCode
    }
}
