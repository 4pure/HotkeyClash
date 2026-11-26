import AppKit

/// Parses the Unicode shortcut strings many apps store in preferences
/// (e.g. AltTab's `"⌥Space"`, `"⌘⇧T"`). Pure and testable.
nonisolated enum ShortcutSymbolParser {
    struct Parsed: Equatable {
        let keyCode: UInt16
        let modifiers: NSEvent.ModifierFlags
    }

    /// Returns nil when the string is empty, modifier-only (no key), or unknown.
    static func parse(_ string: String) -> Parsed? {
        var modifiers: NSEvent.ModifierFlags = []
        var keyPart = ""

        for scalar in string.unicodeScalars {
            switch scalar {
            case "⌘", "":
                modifiers.insert(.command)
            case "⇧":
                modifiers.insert(.shift)
            case "⌥":
                modifiers.insert(.option)
            case "⌃", "⎈":
                modifiers.insert(.control)
            case "🌐":
                modifiers.insert(.function)
            case " ", "\u{00A0}", "\u{2009}":
                // Spaces between glyphs are ignored; a literal Space key is usually
                // written as the word "Space" rather than a gap.
                continue
            default:
                keyPart.unicodeScalars.append(scalar)
            }
        }

        let trimmed = keyPart.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let keyCode = keyCode(for: trimmed) else { return nil }
        return Parsed(keyCode: keyCode, modifiers: modifiers)
    }

    private static func keyCode(for token: String) -> UInt16? {
        let lower = token.lowercased()
        switch lower {
        case "space", "␣", "␠", "空白", "空格":
            return 0x31
        case "tab", "⇥", "↹":
            return 0x30
        case "return", "enter", "↩", "⏎", "↵":
            return 0x24
        case "esc", "escape", "⎋":
            return 0x35
        case "delete", "backspace", "⌫":
            return 0x33
        case "forwarddelete", "⌦":
            return 0x75
        case "left", "←":
            return 0x7B
        case "right", "→":
            return 0x7C
        case "down", "↓":
            return 0x7D
        case "up", "↑":
            return 0x7E
        default:
            break
        }

        if lower.hasPrefix("f"), let n = Int(lower.dropFirst()), (1 ... 19).contains(n) {
            return functionKeyCode(n)
        }

        // Single printable character → reuse the AX character map.
        if token.count == 1 {
            return AccessibilityService.keyCode(for: token)
        }
        return nil
    }

    private static func functionKeyCode(_ n: Int) -> UInt16? {
        // Virtual key codes for F1–F12 on a Mac keyboard.
        let map: [Int: UInt16] = [
            1: 0x7A, 2: 0x78, 3: 0x63, 4: 0x76,
            5: 0x60, 6: 0x61, 7: 0x62, 8: 0x64,
            9: 0x65, 10: 0x6D, 11: 0x67, 12: 0x6F,
            13: 0x69, 14: 0x6B, 15: 0x71,
        ]
        return map[n]
    }
}
