import AppKit
import Foundation
import os

private let logger = Logger(subsystem: "com.hotkeyclash.app", category: "AltTabScanner")

/// Reads AltTab (`com.lwouis.alt-tab-macos`) global shortcuts from its preferences.
///
/// AltTab is popular with Chinese users who call Option “Alt”. Its shortcuts live
/// outside the menu bar as SRShortcut keyed archives; the display form is also
/// stored as a Unicode string (e.g. `"⌥Tab"`, `"⌥Space"`), which is enough for us.
@MainActor
final class AltTabScanner {
    private static let suiteName = "com.lwouis.alt-tab-macos"
    private static let bundleID = "com.lwouis.alt-tab-macos"

    /// Preference keys that hold a full key+modifier shortcut (not hold-only).
    private static let shortcutKeys: [(key: String, action: String)] = [
        ("nextWindowShortcut", "切换下一个窗口"),
        ("nextWindowShortcut2", "切换下一个窗口（第二组）"),
        ("nextWindowShortcut3", "切换下一个窗口（第三组）"),
        ("previousWindowShortcut", "切换上一个窗口"),
        ("nextWindowShortcutWindowless", "切换无窗口应用"),
        ("shortcutsWindowShortcut", "显示快捷键窗口"),
    ]

    func scan() -> [HotkeyBinding] {
        guard isInstalledOrRunning else {
            logger.debug("AltTab not installed/running, skip")
            return []
        }

        let defaults = UserDefaults(suiteName: Self.suiteName)
        var bindings: [HotkeyBinding] = []
        var sawNextWindow = false

        for (key, action) in Self.shortcutKeys {
            guard let dict = defaults?.dictionary(forKey: key),
                  let string = dict["string"] as? String,
                  let parsed = ShortcutSymbolParser.parse(string)
            else {
                continue
            }
            if key.hasPrefix("nextWindowShortcut") {
                sawNextWindow = true
            }
            bindings.append(binding(keyCode: parsed.keyCode, modifiers: parsed.modifiers, action: action))
        }

        // Fresh installs omit nextWindowShortcut from the plist and use the
        // built-in default Option+Tab. Surface that so Alt+Tab style clashes show up.
        if !sawNextWindow {
            bindings.append(binding(keyCode: 0x30, modifiers: [.option], action: "切换下一个窗口（默认）"))
        }

        logger.info("AltTab: found \(bindings.count) bindings")
        return bindings
    }

    private var isInstalledOrRunning: Bool {
        if NSWorkspace.shared.runningApplications.contains(where: {
            $0.bundleIdentifier == Self.bundleID
        }) {
            return true
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) != nil
            || FileManager.default.fileExists(atPath: "/Applications/AltTab.app")
    }

    private func binding(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, action: String)
        -> HotkeyBinding
    {
        HotkeyBinding(
            keyCode: keyCode,
            modifiers: modifiers,
            ownerName: "AltTab",
            ownerBundleID: Self.bundleID,
            action: action,
            source: .configFile
        )
    }
}
