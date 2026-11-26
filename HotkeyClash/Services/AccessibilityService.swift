import AppKit
import ApplicationServices

// Pure Accessibility C-API calls with no shared mutable state, so this is
// nonisolated: the heavy menu traversal can run off the main actor (Apple also
// recommends not calling AX APIs on the main thread).
nonisolated enum AccessibilityService {
    // MARK: - Permission Check

    static func checkPermission() -> Bool {
        let options =
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func requestPermission() {
        let options =
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - Menu Bar Scanning

    /// Returns the menu bar AXUIElement for the app with the given PID.
    /// Returns nil if the app has no menu bar or the AX query fails.
    static func getMenuBar(for pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        var menuBar: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute as CFString, &menuBar)
        // Verify the runtime type before casting. A misbehaving app can populate the
        // attribute with an unexpected CFType, and a force-cast on it would crash.
        guard result == .success, let menuBar,
              CFGetTypeID(menuBar) == AXUIElementGetTypeID()
        else { return nil }
        return (menuBar as! AXUIElement)
    }

    /// Returns the *extras* menu bar AXUIElement for the app with the given PID:
    /// the menu attached to the app's status-bar icon. This is where menu-bar-only
    /// (accessory / LSUIElement) apps expose their shortcuts, since they have no
    /// conventional main menu bar. Returns nil if the app has no status item or the
    /// AX query fails.
    ///
    /// Caveat: status menus are frequently built lazily in `menuNeedsUpdate:`, so
    /// items (and their shortcuts) may only be present while the menu is open.
    static func getExtrasMenuBar(for pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        var menuBar: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(app, kAXExtrasMenuBarAttribute as CFString, &menuBar)
        guard result == .success, let menuBar,
              CFGetTypeID(menuBar) == AXUIElementGetTypeID()
        else { return nil }
        return (menuBar as! AXUIElement)
    }

    /// Returns the children of an AX element, or an empty array if the query fails.
    static func getChildren(of element: AXUIElement) -> [AXUIElement] {
        var children: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children)
        guard result == .success, let array = children as? [AXUIElement] else { return [] }
        return array
    }

    /// Returns the title string of a menu item, or nil if unavailable.
    static func getTitle(of element: AXUIElement) -> String? {
        var title: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &title)
        guard result == .success else { return nil }
        return title as? String
    }

    // MARK: - Menu Item Shortcut Extraction

    /// Extracts the keyboard shortcut assigned to a menu item.
    ///
    /// AX menu items expose shortcuts via:
    /// - `AXMenuItemCmdChar`: the character (e.g. "c", " ", arrow private-use chars)
    /// - `AXMenuItemCmdGlyph`: Carbon menu glyph when the key has no printable char
    /// - `AXMenuItemCmdModifiers`: modifier flags in AX format
    ///
    /// Space and arrow keys often arrive with an empty/unmapped `CmdChar` but a
    /// valid `CmdGlyph` (e.g. glyph 9 = Space). The original scanner ignored glyphs,
    /// so Option+Space-style menu shortcuts never appeared.
    ///
    /// AX modifier flags differ from NSEvent flags:
    /// - `0x00` = no extra modifiers (Command is always implied)
    /// - `0x01` = Shift
    /// - `0x02` = Option
    /// - `0x04` = Control
    /// - `0x08` = no Command (rare, means Command is NOT included)
    /// - `0x10` = Globe (fn)
    ///
    /// Returns nil if the menu item has no shortcut assigned.
    static func getMenuItemShortcut(from menuItem: AXUIElement) -> (
        character: String, modifiers: Int
    )? {
        var cmdMods: CFTypeRef?
        let modsResult = AXUIElementCopyAttributeValue(
            menuItem, "AXMenuItemCmdModifiers" as CFString, &cmdMods
        )
        let mods = modsResult == .success ? (cmdMods as? Int ?? 0) : 0

        var cmdChar: CFTypeRef?
        let charResult = AXUIElementCopyAttributeValue(
            menuItem, "AXMenuItemCmdChar" as CFString, &cmdChar
        )
        if charResult == .success, let char = cmdChar as? String, !char.isEmpty,
           keyCode(for: char) != nil
        {
            return (character: char, modifiers: mods)
        }

        // Fall back to the Carbon menu glyph. Space is glyph 9; arrows and function
        // keys also land here when CmdChar is empty or a private-use character we
        // cannot map from the string alone.
        var cmdGlyph: CFTypeRef?
        let glyphResult = AXUIElementCopyAttributeValue(
            menuItem, "AXMenuItemCmdGlyph" as CFString, &cmdGlyph
        )
        if glyphResult == .success, let glyph = cmdGlyph as? Int,
           let synthetic = character(forGlyph: glyph)
        {
            return (character: synthetic, modifiers: mods)
        }

        // Last resort: keep an unmapped CmdChar so callers can still try keyCode(for:).
        if charResult == .success, let char = cmdChar as? String, !char.isEmpty {
            return (character: char, modifiers: mods)
        }

        return nil
    }

    // MARK: - Modifier Conversion

    /// Converts AX menu item modifier flags to `NSEvent.ModifierFlags`.
    ///
    /// In AX menu items, Command is **always implied** unless the `0x08` flag is set
    /// (which explicitly excludes Command, though this is rare).
    ///
    /// The `0x10` Globe bit is the one that bit us. Ignoring it turned Globe+E into
    /// a bare "E", which is not just wrong on screen: a bare key groups with every
    /// other bare key, so the app invented conflicts that do not exist. Reported as
    /// issue #5 by a user on a non-Apple keyboard, where the distinction between fn
    /// and Globe is not academic.
    static func convertAXModifiers(_ axMods: Int) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []

        // Command is implicit unless 0x08 flag is set
        if axMods & 0x08 == 0 {
            flags.insert(.command)
        }
        if axMods & 0x01 != 0 {
            flags.insert(.shift)
        }
        if axMods & 0x02 != 0 {
            flags.insert(.option)
        }
        if axMods & 0x04 != 0 {
            flags.insert(.control)
        }
        if axMods & 0x10 != 0 {
            flags.insert(.function)
        }

        return flags
    }

    // MARK: - Character to KeyCode Mapping

    /// Converts a character string (from `AXMenuItemCmdChar`) to a macOS virtual key code.
    ///
    /// Maps common printable characters to their corresponding virtual key codes.
    /// Returns nil for unmapped characters (e.g., function keys, special symbols).
    static func keyCode(for character: String) -> UInt16? {
        let charToKeyCode: [String: UInt16] = [
            "a": 0x00, "s": 0x01, "d": 0x02, "f": 0x03, "h": 0x04, "g": 0x05,
            "z": 0x06, "x": 0x07, "c": 0x08, "v": 0x09, "b": 0x0B, "q": 0x0C,
            "w": 0x0D, "e": 0x0E, "r": 0x0F, "y": 0x10, "t": 0x11,
            "1": 0x12, "2": 0x13, "3": 0x14, "4": 0x15, "6": 0x16, "5": 0x17,
            "=": 0x18, "9": 0x19, "7": 0x1A, "-": 0x1B, "8": 0x1C, "0": 0x1D,
            "]": 0x1E, "o": 0x1F, "u": 0x20, "[": 0x21, "i": 0x22, "p": 0x23,
            "l": 0x25, "j": 0x26, "'": 0x27, "k": 0x28, ";": 0x29,
            "\\": 0x2A, ",": 0x2B, "/": 0x2C, "n": 0x2D, "m": 0x2E, ".": 0x2F,
            "`": 0x32, " ": 0x31,
        ]
        // Some special keys (return, tab, escape, delete) arrive as literal control
        // characters in AXMenuItemCmdChar rather than via the glyph attribute.
        // Arrow keys often arrive as Apple private-use characters (U+F700–F703).
        let specialChars: [Character: UInt16] = [
            "\r": 0x24, "\n": 0x24, "\t": 0x30, "\u{1B}": 0x35,
            "\u{08}": 0x33, "\u{7F}": 0x33, "\u{03}": 0x4C,
            "\u{F700}": 0x7E, // Up
            "\u{F701}": 0x7D, // Down
            "\u{F702}": 0x7B, // Left
            "\u{F703}": 0x7C, // Right
            "\u{F704}": 0x7A, // F1
            "\u{F705}": 0x78, // F2
            "\u{F706}": 0x63, // F3
            "\u{F707}": 0x76, // F4
            "\u{F708}": 0x60, // F5
            "\u{F709}": 0x61, // F6
            "\u{F70A}": 0x62, // F7
            "\u{F70B}": 0x64, // F8
            "\u{F70C}": 0x65, // F9
            "\u{F70D}": 0x6D, // F10
            "\u{F70E}": 0x67, // F11
            "\u{F70F}": 0x6F, // F12
            "\u{F728}": 0x75, // Forward delete
            "\u{F729}": 0x73, // Home
            "\u{F72B}": 0x77, // End
            "\u{F72C}": 0x74, // Page up
            "\u{F72D}": 0x79, // Page down
        ]
        if let scalar = character.first, let code = specialChars[scalar] {
            return code
        }
        return charToKeyCode[character.lowercased()]
    }

    // MARK: - Glyph Mapping

    /// Synthetic characters used when only `AXMenuItemCmdGlyph` is available.
    /// Kept as ordinary strings so they reuse `keyCode(for:)`.
    private static func character(forGlyph glyph: Int) -> String? {
        // Carbon Menus.h glyph codes observed on modern macOS.
        switch glyph {
        case 2, 3: "\t" // Tab / Shift+Tab (same key code)
        case 4: "\r" // Return / Enter
        case 9: " " // Space — the Alt/Option+Space miss
        case 23: "\u{08}" // Delete
        case 27: "\u{1B}" // Escape
        case 100: "\u{F702}" // Left arrow
        case 101: "\u{F703}" // Right arrow
        case 104: "\u{F700}" // Up arrow
        case 106: "\u{F701}" // Down arrow
        case 111: "\u{F704}" // F1 … (common F-key glyph base; 111–122 ≈ F1–F12)
        case 112: "\u{F705}"
        case 113: "\u{F706}"
        case 114: "\u{F707}"
        case 115: "\u{F708}"
        case 116: "\u{F709}"
        case 117: "\u{F70A}"
        case 118: "\u{F70B}"
        case 119: "\u{F70C}"
        case 120: "\u{F70D}"
        case 121: "\u{F70E}"
        case 122: "\u{F70F}"
        default: nil
        }
    }
}
