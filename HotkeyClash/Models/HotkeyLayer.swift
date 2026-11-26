import Foundation

/// Where in the macOS keyboard event stack a binding is hooked.
///
/// A keypress travels up a fairly well documented stack, and the first layer
/// that claims it usually swallows it before anything above ever sees it.
/// Karabiner rewrites the event inside a virtual keyboard driver, so it acts
/// first; CGEvent taps get the next look; then the system's own symbolic
/// hotkeys; then Carbon global hotkeys; and last of all the frontmost app's
/// menu. That ordering is the entire basis for the likely-winner hint.
///
/// It is a heuristic, not a promise. Two tools on the same layer are decided by
/// registration order, which no config file on disk records. Watching a real
/// keypress is the only way to be certain, and that is what the planned live
/// test mode is for.
///
/// Ordering is by raw value: lower means earlier in the stack, which means more
/// likely to win.
nonisolated enum HotkeyLayer: Int, CaseIterable, Comparable, Sendable {
    /// Karabiner-Elements. Remaps in a virtual HID driver, below the OS.
    case driver = 0
    /// CGEvent tap (skhd, BetterTouchTool, the Keyboard Maestro engine).
    case eventTap = 1
    /// A macOS symbolic hotkey.
    case system = 2
    /// Carbon `RegisterEventHotKey` (Hammerspoon, Alfred, HotkeyClash itself).
    case globalHotKey = 3
    /// An always-on tool whose hook point we do not recognise.
    case otherGlobal = 4
    /// An app menu item. Only live while that app is frontmost.
    case menuItem = 5

    static func < (lhs: HotkeyLayer, rhs: HotkeyLayer) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    // MARK: - Classification

    /// Maps a binding to its layer.
    ///
    /// Config-file bindings are the interesting case: the `.configFile` source
    /// lumps six very different tools together, so we look at who owns the
    /// binding. Bundle ID where there is one, owner name for skhd, which is a
    /// bare daemon with no bundle.
    static func classify(_ binding: HotkeyBinding) -> HotkeyLayer {
        switch binding.source {
        case .systemShortcut: .system
        case .menuBar: .menuItem
        case .globalHotkey: .globalHotKey
        case .configFile: configFileLayer(for: binding)
        }
    }

    private static func configFileLayer(for binding: HotkeyBinding) -> HotkeyLayer {
        switch binding.ownerBundleID ?? binding.ownerName {
        case "org.pqrs.Karabiner-Elements":
            .driver
        case "skhd", "com.hegenberg.BetterTouchTool", "com.stairways.keyboardmaestro.engine",
             "com.lwouis.alt-tab-macos":
            .eventTap
        case "org.hammerspoon.Hammerspoon", "com.runningwithcrayons.Alfred":
            .globalHotKey
        case "com.iflytek.inputmethod.iFlytekIME",
             "com.sogou.SogouInput",
             "com.tencent.inputmethod.wetype":
            .eventTap
        default:
            .otherGlobal
        }
    }

    // MARK: - Display

    /// Short badge text for the detail pane.
    var label: String {
        switch self {
        case .driver: "驱动层"
        case .eventTap: "事件监听"
        case .system: "系统"
        case .globalHotKey: "全局快捷键"
        case .otherGlobal: "全局"
        case .menuItem: "菜单项"
        }
    }

    /// One sentence on why this layer sits where it does. Shown as the reasoning
    /// behind the winner hint, so it has to make sense on its own.
    var explanation: String {
        switch self {
        case .driver:
            "在虚拟键盘驱动中重映射，macOS 与任何应用看到按键之前就已处理。"
        case .eventTap:
            "通过 CGEvent 监听挂钩，比系统自带快捷键更早看到按键，并可将其吞掉。"
        case .system:
            "macOS 系统快捷键。它优于应用级快捷键，但事件监听可以抢先截获。"
        case .globalHotKey:
            "通过 Carbon 注册的全局快捷键。可在全系统触发，但前提是栈中更低层没有先占用该键。"
        case .otherGlobal:
            "始终生效的全局快捷键。HotkeyClash 无法确定该工具挂在哪一层，此处位置仅为推测。"
        case .menuItem:
            "应用菜单快捷键。仅在该应用位于前台、且没有全局快捷键占用时才会触发。"
        }
    }
}
