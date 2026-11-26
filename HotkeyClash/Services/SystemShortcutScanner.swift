import AppKit
import os

private let logger = Logger(subsystem: "com.hotkeyclash.app", category: "SystemShortcutScanner")

@MainActor
final class SystemShortcutScanner {
    func scan() -> [HotkeyBinding] {
        guard let defaults = UserDefaults(suiteName: "com.apple.symbolichotkeys"),
              let hotkeys = defaults.dictionary(forKey: "AppleSymbolicHotKeys")
        else {
            logger.warning("Could not read com.apple.symbolichotkeys")
            return []
        }

        var bindings: [HotkeyBinding] = []

        for (idString, value) in hotkeys {
            guard let entry = value as? [String: Any] else { continue }

            // Only include enabled shortcuts
            let enabled = entry["enabled"] as? Bool ?? false
            guard enabled,
                  let valueDict = entry["value"] as? [String: Any],
                  let parameters = valueDict["parameters"] as? [Any],
                  parameters.count >= 3
            else { continue }

            // parameters: [charOrFFFF, keyCode, carbonModifiers]
            guard let keyCodeValue = parameters[1] as? Int,
                  let carbonMods = parameters[2] as? Int,
                  let keyCode = UInt16(exactly: keyCodeValue)
            else { continue }
            let modifiers = convertCarbonModifiers(carbonMods)

            // Skip entries with no key code (some system shortcuts have keyCode 65535 / 0xFFFF)
            if keyCode == 0xFFFF {
                continue
            }

            let shortcutID = Int(idString) ?? -1
            let name = shortcutNames[shortcutID] ?? "系统快捷键 \(idString)"

            let binding = HotkeyBinding(
                keyCode: keyCode,
                modifiers: modifiers,
                ownerName: "macOS",
                ownerBundleID: "com.apple.systempreferences",
                action: name,
                source: .systemShortcut
            )
            bindings.append(binding)
        }

        logger.info("System shortcuts: found \(bindings.count) bindings")
        return bindings
    }

    // MARK: - Carbon Modifier Conversion

    /// Converts Carbon modifier flags from the symbolichotkeys plist to NSEvent.ModifierFlags.
    ///
    /// The plist stores modifiers as a bitmask using Carbon constants:
    /// - Bit 17 (131072)  = Shift
    /// - Bit 18 (262144)  = Control
    /// - Bit 19 (524288)  = Option
    /// - Bit 20 (1048576) = Command
    /// - Bit 23 (8388608) = Globe / Function (used by window tiling etc.)
    private func convertCarbonModifiers(_ carbonMods: Int) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if carbonMods & 131_072 != 0 {
            flags.insert(.shift)
        }
        if carbonMods & 262_144 != 0 {
            flags.insert(.control)
        }
        if carbonMods & 524_288 != 0 {
            flags.insert(.option)
        }
        if carbonMods & 1_048_576 != 0 {
            flags.insert(.command)
        }
        if carbonMods & 8_388_608 != 0 {
            flags.insert(.function)
        }
        return flags
    }

    // MARK: - Known Shortcut Names

    /// Maps symbolic hotkey IDs to Chinese names from macOS Keyboard Settings
    /// (`DefaultShortcutsTable.xml` + `zh_CN` loctable).
    private let shortcutNames: [Int: String] = [
        7: "将焦点移到菜单栏",
        8: "将焦点移到程序坞",
        9: "将焦点移到活跃窗口或下一个窗口",
        10: "将焦点移到窗口工具栏",
        11: "将焦点移到浮动窗口",
        12: "打开或关闭键盘访问",
        13: "更改 Tab 键移动焦点的方式",
        15: "打开或关闭缩放",
        17: "放大",
        19: "缩小",
        21: "反转颜色",
        23: "打开或关闭平滑图像",
        25: "增强对比度",
        26: "降低对比度",
        27: "将焦点移到下一个窗口",
        28: "将屏幕图片保存为文件",
        29: "将屏幕图片拷贝到剪贴板",
        30: "将所选区域的图片保存为文件",
        31: "将所选区域的图片拷贝到剪贴板",
        32: "调度中心",
        33: "应用程序窗口",
        34: "调度中心（慢速）",
        35: "应用程序窗口（慢速）",
        36: "显示桌面",
        37: "显示桌面（慢速）",
        52: "打开/关闭隐藏程序坞",
        53: "降低显示器亮度",
        54: "提高显示器亮度",
        55: "降低显示器亮度",
        56: "提高显示器亮度",
        57: "将焦点移到状态菜单",
        59: "打开或关闭旁白",
        60: "选择上一个输入法",
        61: "选择「输入法」菜单中的下一个输入法",
        64: "显示「聚焦」搜索",
        65: "显示「访达」搜索窗口",
        79: "向左移动一个空间",
        80: "向左移动一个空间（慢速）",
        81: "向右移动一个空间",
        82: "向右移动一个空间（慢速）",
        98: "显示帮助菜单",
        156: "显示/隐藏手写输入",
        159: "显示关联菜单",
        160: "显示 App",
        162: "显示辅助功能快捷键",
        163: "显示通知中心",
        175: "打开/关闭勿扰模式",
        179: "打开或关闭焦点跟随",
        181: "将触控栏的图片保存为文件",
        182: "将触控栏的图片拷贝到剪贴板",
        184: "截屏和录制选项",
        190: "快速备忘录",
        215: "打开或关闭实时字幕",
        216: "暂停或继续转写文本",
        217: "打开或关闭键入以说话",
        218: "在转写电脑音频和麦克风之间切换",
        219: "打开或关闭在屏幕上保留",
        222: "打开/关闭台前调度",
        223: "打开或关闭演讲者前置（大）",
        224: "打开或关闭演讲者前置（小）",
        225: "打开或关闭实时语音",
        226: "开关可见性",
        227: "暂停或恢复语音",
        228: "取消语音",
        229: "隐藏或显示短语",
        230: "打开或关闭朗读所选内容",
        231: "打开或关闭朗读指针下方的项目",
        232: "打开或关闭键入反馈",
        233: "最小化",
        235: "缩放",
        237: "填充",
        238: "居中",
        239: "恢复上一个大小",
        240: "平铺左半部",
        241: "平铺右半部",
        242: "平铺上半部",
        243: "平铺下半部",
        244: "平铺左上角四分之一",
        245: "平铺右上角四分之一",
        246: "平铺左下角四分之一",
        247: "平铺右下角四分之一",
        248: "左和右排列",
        249: "右和左排列",
        250: "上和下排列",
        251: "下和上排列",
        256: "四分排列",
        257: "全屏幕平铺到左侧",
        258: "全屏幕平铺到右侧",
        260: "游戏叠层",
        261: "问问 Siri 有关所选区域的信息",
        263: "问问 Siri 有关活跃窗口的信息",
    ]
}
