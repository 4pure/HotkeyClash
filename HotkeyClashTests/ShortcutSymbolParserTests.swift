import AppKit
import Testing
@testable import HotkeyClash

@Suite("ShortcutSymbolParser")
struct ShortcutSymbolParserTests {

    @Test("Option+Space parses from Unicode / word forms")
    func optionSpace() {
        let a = ShortcutSymbolParser.parse("⌥Space")
        #expect(a?.keyCode == 0x31)
        #expect(a?.modifiers == [.option])

        let b = ShortcutSymbolParser.parse("⌥空格")
        #expect(b?.keyCode == 0x31)
        #expect(b?.modifiers == [.option])
    }

    @Test("Command+Shift letter combos parse")
    func commandShift() {
        let parsed = ShortcutSymbolParser.parse("⌘⇧T")
        #expect(parsed?.keyCode == 0x11) // T
        #expect(parsed?.modifiers == [.command, .shift])
    }

    @Test("Modifier-only strings return nil")
    func modifierOnly() {
        #expect(ShortcutSymbolParser.parse("⌘") == nil)
        #expect(ShortcutSymbolParser.parse("⌥") == nil)
        #expect(ShortcutSymbolParser.parse("") == nil)
    }

    @Test("Option+Tab parses")
    func optionTab() {
        let parsed = ShortcutSymbolParser.parse("⌥Tab")
        #expect(parsed?.keyCode == 0x30)
        #expect(parsed?.modifiers == [.option])
    }
}
