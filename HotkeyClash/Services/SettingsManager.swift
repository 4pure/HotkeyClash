import Carbon
import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class SettingsManager {
    static let shared = SettingsManager()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let launchAtLogin = "launchAtLogin"
        static let silentLaunch = "silentLaunch"
        static let closeMinimizesToTray = "closeMinimizesToTray"
        static let scanOnLaunch = "scanOnLaunch"
        static let globalShortcutKeyCode = "globalShortcutKeyCode"
        static let globalShortcutModifiers = "globalShortcutModifiers"
        static let globalShortcutEnabled = "globalShortcutEnabled"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let scanRunningApps = "scanRunningApps"
        static let scanConfigFiles = "scanConfigFiles"
        static let scanSystemShortcuts = "scanSystemShortcuts"
        static let includeBackgroundApps = "includeBackgroundApps"
        static let autoRescanOnAppChange = "autoRescanOnAppChange"
        static let notifyOnNewConflicts = "notifyOnNewConflicts"
        static let keepPanelOpen = "keepPanelOpen"
        static let panelOriginX = "panelOriginX"
        static let panelOriginY = "panelOriginY"
        static let hasSavedPanelOrigin = "hasSavedPanelOrigin"
        static let panelTextSize = "panelTextSize"
    }

    static let defaultShortcutKeyCode: UInt32 = 0x04 // H
    static let defaultShortcutModifiers: UInt32 = .init(cmdKey | shiftKey)

    private init() {
        defaults.register(defaults: [
            Keys.launchAtLogin: false,
            Keys.scanOnLaunch: true,
            Keys.globalShortcutKeyCode: Self.defaultShortcutKeyCode,
            Keys.globalShortcutModifiers: Self.defaultShortcutModifiers,
            Keys.globalShortcutEnabled: true,
            Keys.scanRunningApps: true,
            Keys.scanConfigFiles: true,
            Keys.scanSystemShortcuts: true,
            Keys.includeBackgroundApps: true,
            Keys.autoRescanOnAppChange: true,
        ])

        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        silentLaunch = defaults.bool(forKey: Keys.silentLaunch)
        closeMinimizesToTray = defaults.bool(forKey: Keys.closeMinimizesToTray)
        scanOnLaunch = defaults.bool(forKey: Keys.scanOnLaunch)
        globalShortcutKeyCode = UInt32(defaults.integer(forKey: Keys.globalShortcutKeyCode))
        globalShortcutModifiers = UInt32(defaults.integer(forKey: Keys.globalShortcutModifiers))
        globalShortcutEnabled = defaults.bool(forKey: Keys.globalShortcutEnabled)
        scanRunningApps = defaults.bool(forKey: Keys.scanRunningApps)
        scanConfigFiles = defaults.bool(forKey: Keys.scanConfigFiles)
        scanSystemShortcuts = defaults.bool(forKey: Keys.scanSystemShortcuts)
        includeBackgroundApps = defaults.bool(forKey: Keys.includeBackgroundApps)
        autoRescanOnAppChange = defaults.bool(forKey: Keys.autoRescanOnAppChange)
        notifyOnNewConflicts = defaults.bool(forKey: Keys.notifyOnNewConflicts)
        keepPanelOpen = defaults.bool(forKey: Keys.keepPanelOpen)
        panelTextSize =
            PanelTextSize(rawValue: defaults.integer(forKey: Keys.panelTextSize)) ?? .standard
    }

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Keys.hasCompletedOnboarding) }
        set { defaults.set(newValue, forKey: Keys.hasCompletedOnboarding) }
    }

    var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Keys.launchAtLogin)
            if launchAtLogin {
                try? SMAppService.mainApp.register()
            } else {
                try? SMAppService.mainApp.unregister()
            }
        }
    }

    /// 启动时不弹出主窗口，只留菜单栏托盘；双击托盘或点 Dock 再打开。
    var silentLaunch: Bool {
        didSet { defaults.set(silentLaunch, forKey: Keys.silentLaunch) }
    }

    /// 点主窗口红灯关闭时隐藏到菜单栏托盘，而不是销毁窗口（⌘Q 仍退出）。
    var closeMinimizesToTray: Bool {
        didSet { defaults.set(closeMinimizesToTray, forKey: Keys.closeMinimizesToTray) }
    }

    /// 供关闭拦截器在读取偏好时使用（与实例属性同源）。
    nonisolated static func isSilentLaunchEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: Keys.silentLaunch)
    }

    nonisolated static func isCloseMinimizesToTrayEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: Keys.closeMinimizesToTray)
    }

    var scanOnLaunch: Bool {
        didSet { defaults.set(scanOnLaunch, forKey: Keys.scanOnLaunch) }
    }

    var globalShortcutKeyCode: UInt32 {
        didSet { defaults.set(globalShortcutKeyCode, forKey: Keys.globalShortcutKeyCode) }
    }

    var globalShortcutModifiers: UInt32 {
        didSet { defaults.set(globalShortcutModifiers, forKey: Keys.globalShortcutModifiers) }
    }

    /// Off means no global shortcut at all, for people who only ever open the
    /// window from the Dock or menu bar icon. A separate flag rather than a
    /// blanked-out combo, so turning it back on brings back the one they had.
    var globalShortcutEnabled: Bool {
        didSet { defaults.set(globalShortcutEnabled, forKey: Keys.globalShortcutEnabled) }
    }

    // MARK: - Scan sources

    /// Scan menu bar shortcuts of running apps (needs Accessibility permission).
    var scanRunningApps: Bool {
        didSet { defaults.set(scanRunningApps, forKey: Keys.scanRunningApps) }
    }

    /// Scan automation tool config files (Karabiner-Elements, skhd, Keyboard Maestro, BetterTouchTool).
    var scanConfigFiles: Bool {
        didSet { defaults.set(scanConfigFiles, forKey: Keys.scanConfigFiles) }
    }

    /// Scan macOS system (symbolic) hotkeys.
    var scanSystemShortcuts: Bool {
        didSet { defaults.set(scanSystemShortcuts, forKey: Keys.scanSystemShortcuts) }
    }

    /// Include menu-bar-only / agent apps (LSUIElement, no Dock icon) when scanning
    /// running apps. Their status-item menus are scanned; their inherited main menu
    /// is skipped to avoid sweeping in invisible system agents.
    var includeBackgroundApps: Bool {
        didSet { defaults.set(includeBackgroundApps, forKey: Keys.includeBackgroundApps) }
    }

    /// Rescan by itself when apps launch or quit, so the results and the badge do
    /// not quietly go stale. On by default: a wrong count is worse than a scan.
    var autoRescanOnAppChange: Bool {
        didSet { defaults.set(autoRescanOnAppChange, forKey: Keys.autoRescanOnAppChange) }
    }

    /// Post a notification when a background rescan turns up conflicts that weren't
    /// there before. Off by default and needs the OS notification permission, so it
    /// stays silent until the user asks for it (unlike the always-useful auto rescan
    /// above, which only reads what is already on screen).
    var notifyOnNewConflicts: Bool {
        didSet { defaults.set(notifyOnNewConflicts, forKey: Keys.notifyOnNewConflicts) }
    }

    /// Legacy pin preference from the old floating panel. Kept so existing
    /// UserDefaults keys remain readable; the main window no longer uses it.
    var keepPanelOpen: Bool {
        didSet { defaults.set(keepPanelOpen, forKey: Keys.keepPanelOpen) }
    }

    /// How large the main window draws its text. Stored as the raw step, so a
    /// missing key reads as 0, which is the default size.
    var panelTextSize: PanelTextSize {
        didSet { defaults.set(panelTextSize.rawValue, forKey: Keys.panelTextSize) }
    }

    // MARK: - Legacy panel position

    /// Former floating-panel origin. Unused by the main window; retained for
    /// UserDefaults compatibility with older installs.
    var panelOrigin: CGPoint? {
        get {
            guard defaults.bool(forKey: Keys.hasSavedPanelOrigin) else { return nil }
            return CGPoint(
                x: defaults.double(forKey: Keys.panelOriginX),
                y: defaults.double(forKey: Keys.panelOriginY)
            )
        }
        set {
            guard let newValue else {
                defaults.set(false, forKey: Keys.hasSavedPanelOrigin)
                return
            }
            defaults.set(newValue.x, forKey: Keys.panelOriginX)
            defaults.set(newValue.y, forKey: Keys.panelOriginY)
            defaults.set(true, forKey: Keys.hasSavedPanelOrigin)
        }
    }
}
