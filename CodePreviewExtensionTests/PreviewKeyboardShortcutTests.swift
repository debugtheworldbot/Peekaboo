import XCTest

final class PreviewKeyboardShortcutTests: XCTestCase {
    func testCommandFIsRecognizedByPhysicalKeyWhenCharactersAreUnavailable() {
        let shortcut = PreviewKeyboardShortcut(
            keyCode: PreviewKeyboardShortcut.KeyCode.f,
            charactersIgnoringModifiers: nil,
            modifierFlags: [.command]
        )

        XCTAssertEqual(shortcut.action, .showFind)
    }

    func testCommandGAndShiftCommandGUseSearchNavigationActions() {
        let next = PreviewKeyboardShortcut(
            keyCode: PreviewKeyboardShortcut.KeyCode.g,
            charactersIgnoringModifiers: nil,
            modifierFlags: [.command]
        )
        let previous = PreviewKeyboardShortcut(
            keyCode: PreviewKeyboardShortcut.KeyCode.g,
            charactersIgnoringModifiers: nil,
            modifierFlags: [.command, .shift]
        )

        XCTAssertEqual(next.action, .findNext)
        XCTAssertEqual(previous.action, .findPrevious)
    }

    func testPhysicalKeyFallbackDoesNotOverrideAvailableCharacter() {
        let shortcut = PreviewKeyboardShortcut(
            keyCode: PreviewKeyboardShortcut.KeyCode.f,
            charactersIgnoringModifiers: "u",
            modifierFlags: [.command]
        )

        XCTAssertNil(shortcut.action)
    }

    func testEscapeOnlyMapsWhenSearchIsVisible() {
        let escape = PreviewKeyboardShortcut(
            keyCode: PreviewKeyboardShortcut.KeyCode.escape,
            charactersIgnoringModifiers: nil,
            modifierFlags: []
        )

        XCTAssertNil(escape.action)
        XCTAssertEqual(escape.action(searchIsVisible: true), .closeFind)
    }
}
