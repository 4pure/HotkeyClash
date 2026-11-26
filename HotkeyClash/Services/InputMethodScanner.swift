import AppKit
import Foundation
import os

private let logger = Logger(subsystem: "com.hotkeyclash.app", category: "InputMethodScanner")

/// Scans Chinese input-method preferences for global hotkeys such as Option+Space.
///
/// Third-party IMEs (iFlytek / Sogou / WeChat) register hotkeys outside the menu
/// bar and outside `com.apple.symbolichotkeys`, so the stock scanners miss them.
/// Prefs are usually small JSON blobs keyed like `startSpeechingKey`.
@MainActor
final class InputMethodScanner {
    private struct Source {
        let ownerName: String
        let bundleID: String
        /// Preference domains to try (container + group + bare).
        let domains: [String]
        /// Known action labels for preference keys.
        let actionNames: [String: String]
    }

    private let sources: [Source] = [
        Source(
            ownerName: "讯飞输入法",
            bundleID: "com.iflytek.inputmethod.iFlytekIME",
            domains: [
                "com.iflytek.inputmethod.iFlytekIME",
                "QM72BQYUL3.com.iflytek.iFlytekIME",
            ],
            actionNames: [
                "startSpeechingKey": "语音输入",
                "chineseCharacterFormSwitchingKey": "简繁切换",
                "englishInputKey": "英文输入",
                "punctuationKey": "中英标点切换",
                "traditionSwitchKey": "简繁切换",
                "fnHotKey": "功能快捷键",
                "statusBarHotKey": "状态栏快捷键",
                "panelHotKey": "面板快捷键",
                "switchKey": "切换快捷键",
            ]
        ),
        Source(
            ownerName: "搜狗输入法",
            bundleID: "com.sogou.SogouInput",
            domains: [
                "com.sogou.SogouInput",
                "com.sogou.inputmethod.sogou",
            ],
            actionNames: [
                "HotKey": "全局快捷键",
                "GlobalHotKey": "全局快捷键",
                "SwitchHotKey": "切换快捷键",
                "startSpeechingKey": "语音输入",
            ]
        ),
        Source(
            ownerName: "微信输入法",
            bundleID: "com.tencent.inputmethod.wetype",
            domains: [
                "com.tencent.inputmethod.wetype",
                "com.tencent.Wetype",
            ],
            actionNames: [
                "hotKey": "全局快捷键",
                "switchHotKey": "切换快捷键",
                "panelHotKey": "面板快捷键",
            ]
        ),
    ]

    func scan() -> [HotkeyBinding] {
        var bindings: [HotkeyBinding] = []
        for source in sources {
            bindings.append(contentsOf: scan(source: source))
        }
        logger.info("Input methods: found \(bindings.count) bindings")
        return bindings
    }

    private func scan(source: Source) -> [HotkeyBinding] {
        var found: [HotkeyBinding] = []
        var seenCombos = Set<String>()

        for domain in source.domains {
            let defaults = UserDefaults(suiteName: domain)
            let dict = defaults?.dictionaryRepresentation() ?? [:]
            appendBindings(
                from: dict,
                source: source,
                seenCombos: &seenCombos,
                into: &found
            )
        }

        // Also read container preference files directly — suiteName can miss
        // sandboxed IME containers depending on the host app's entitlements.
        let home = FileManager.default.homeDirectoryForCurrentUser
        let containerURL = home.appendingPathComponent(
            "Library/Containers/\(source.bundleID)/Data/Library/Preferences/\(source.bundleID).plist"
        )
        if let data = try? Data(contentsOf: containerURL),
           let plist = try? PropertyListSerialization
               .propertyList(from: data, options: [], format: nil) as? [String: Any]
        {
            appendBindings(
                from: plist,
                source: source,
                seenCombos: &seenCombos,
                into: &found
            )
        }

        return found
    }

    private func appendBindings(
        from dict: [String: Any],
        source: Source,
        seenCombos: inout Set<String>,
        into found: inout [HotkeyBinding]
    ) {
        for (key, value) in dict {
            guard let parsedList = parseHotKeyValue(value) else { continue }
            let action = source.actionNames[key] ?? key
            for parsed in parsedList {
                let comboKey = "\(parsed.keyCode)|\(parsed.modifiers.rawValue)"
                guard seenCombos.insert(comboKey).inserted else { continue }
                found.append(
                    HotkeyBinding(
                        keyCode: parsed.keyCode,
                        modifiers: parsed.modifiers,
                        ownerName: source.ownerName,
                        ownerBundleID: source.bundleID,
                        action: action,
                        source: .configFile
                    )
                )
            }
        }
    }

    /// Accepts JSON Data/String blobs used by iFlytek-style prefs, or Unicode shortcut strings.
    private func parseHotKeyValue(_ value: Any) -> [ShortcutSymbolParser.Parsed]? {
        if let string = value as? String {
            if let parsed = ShortcutSymbolParser.parse(string) {
                return [parsed]
            }
            if let data = string.data(using: .utf8), let fromJSON = parseJSONHotKey(data) {
                return fromJSON
            }
            return nil
        }
        if let data = value as? Data {
            if let string = String(data: data, encoding: .utf8),
               let parsed = ShortcutSymbolParser.parse(string)
            {
                return [parsed]
            }
            if let fromJSON = parseJSONHotKey(data) {
                return fromJSON
            }
            return nil
        }
        if let dict = value as? [String: Any] {
            return parseJSONObject(dict)
        }
        return nil
    }

    /// iFlytek stores hotkeys as JSON like:
    /// `{"option":{"keyCode":49}}`, `{"alt":{"characters":" "}}`, or `{"none":{}}`.
    private func parseJSONHotKey(_ data: Data) -> [ShortcutSymbolParser.Parsed]? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        if let dict = obj as? [String: Any] {
            return parseJSONObject(dict)
        }
        return nil
    }

    private func parseJSONObject(_ dict: [String: Any]) -> [ShortcutSymbolParser.Parsed]? {
        if dict.count == 1, dict.keys.map({ $0.lowercased() }).contains("none") {
            return nil
        }

        var modifiers: NSEvent.ModifierFlags = []
        var keyCode: UInt16?
        var characters: String?

        for (rawKey, rawValue) in dict {
            let key = rawKey.lowercased()
            switch key {
            case "command", "cmd":
                modifiers.insert(.command)
            case "shift":
                modifiers.insert(.shift)
            case "option", "opt", "alt":
                modifiers.insert(.option)
            case "control", "ctrl":
                modifiers.insert(.control)
            case "function", "fn", "globe":
                modifiers.insert(.function)
            case "keycode", "key_code", "vk":
                if let n = intValue(rawValue), let code = UInt16(exactly: n) {
                    keyCode = code
                }
            case "characters", "character", "key", "char":
                characters = rawValue as? String
            default:
                // Nested form: {"option":{"keyCode":49}}
                if let nested = rawValue as? [String: Any] {
                    if ["command", "cmd"].contains(key) {
                        modifiers.insert(.command)
                    }
                    if key == "shift" {
                        modifiers.insert(.shift)
                    }
                    if ["option", "opt", "alt"].contains(key) {
                        modifiers.insert(.option)
                    }
                    if ["control", "ctrl"].contains(key) {
                        modifiers.insert(.control)
                    }
                    if let n = intValue(nested["keyCode"]) ?? intValue(nested["key_code"]),
                       let code = UInt16(exactly: n)
                    {
                        keyCode = code
                    }
                    if let ch = nested["characters"] as? String ?? nested["character"] as? String {
                        characters = ch
                    }
                }
            }
        }

        if keyCode == nil, let characters, let mapped = AccessibilityService.keyCode(for: characters) {
            keyCode = mapped
        }
        guard let keyCode else { return nil }
        if modifiers.isEmpty, keyCode == 0 {
            return nil
        }
        return [ShortcutSymbolParser.Parsed(keyCode: keyCode, modifiers: modifiers)]
    }

    private func intValue(_ value: Any?) -> Int? {
        switch value {
        case let n as Int: n
        case let n as NSNumber: n.intValue
        default: nil
        }
    }
}
