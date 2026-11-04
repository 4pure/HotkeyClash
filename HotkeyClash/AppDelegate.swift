import AppKit
import os
import SwiftUI

private let logger = Logger(subsystem: "com.hotkeyclash.app", category: "AppDelegate")

@MainActor
@Observable
final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) weak var shared: AppDelegate?

    let scanner = ShortcutScanner()
    private(set) var shortcutTester: ShortcutTester?
    private(set) var isReady = false
    private(set) var showOnboarding = false

    private var statusBar: StatusBarController!
    private var scanTask: Task<Void, Never>?
    private var didCompleteSetup = false
    private var workspaceWatcher: WorkspaceWatcher?
    private let conflictNotifier = ConflictNotifier()
    private var activationObserver: NSObjectProtocol?
    private var windowBecomeKeyObserver: NSObjectProtocol?

    /// 本次会话静默启动：启动阶段把主窗口 orderOut，双击托盘或点 Dock 再显示。
    private var isSilentLaunchSession = false
    /// 主窗口已按「关闭时最小化到托盘」收起。
    private var isHiddenOnClose = false
    private var closeInterceptor: PrimaryWindowCloseInterceptor!

    /// 最近一个非本应用的前台应用，快捷键实测时用来交还焦点。
    private(set) var previousApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        closeInterceptor = PrimaryWindowCloseInterceptor { [weak self] in
            self?.hidePrimaryWindowsOnClose()
        }
        startTrackingFrontmostApp()

        if !SettingsManager.shared.hasCompletedOnboarding {
            showOnboarding = true
            return
        }

        // 尽早进入静默会话，减少主窗口闪一下。
        let shouldSilentLaunch = SettingsManager.isSilentLaunchEnabled()
        if shouldSilentLaunch {
            beginSilentLaunchSession()
        }

        completeAppSetup()

        if shouldSilentLaunch {
            hidePrimaryWindows()
        }
    }

    func finishOnboarding() {
        SettingsManager.shared.hasCompletedOnboarding = true
        showOnboarding = false
        completeAppSetup()
    }

    // MARK: - App Setup

    private func completeAppSetup() {
        guard !didCompleteSetup else { return }
        didCompleteSetup = true

        statusBar = StatusBarController { [weak self] in
            self?.showMainWindow()
        }

        shortcutTester = ShortcutTester(
            appToRestore: { [weak self] in self?.previousApp },
            onListeningChanged: { _ in
                // 主窗口不再因点击外部而关闭，实测时无需挂起 dismiss。
            }
        )

        let settings = SettingsManager.shared
        HotKeyManager.shared.onTrigger = { [weak self] in
            self?.showMainWindow()
        }
        if settings.globalShortcutEnabled {
            HotKeyManager.shared.reregister(
                keyCode: settings.globalShortcutKeyCode,
                modifiers: settings.globalShortcutModifiers
            )
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRescan),
            name: .triggerRescan,
            object: nil
        )

        startWorkspaceWatcher()

        if settings.scanOnLaunch, AccessibilityService.checkPermission() {
            startScan(rescan: false)
        }

        isReady = true
        logger.info("HotkeyClash launched")
    }

    func applicationWillTerminate(_ notification: Notification) {
        workspaceWatcher?.stop()
        shortcutTester?.cancel()
        HotKeyManager.shared.unregister()
        if let activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
        }
        if let windowBecomeKeyObserver {
            NotificationCenter.default.removeObserver(windowBecomeKeyObserver)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 静默启动 / 关窗到托盘只是 orderOut；不要因为「看不见窗」就退出。
        if isSilentLaunchSession || isHiddenOnClose { return false }
        if SettingsManager.isCloseMinimizesToTrayEnabled() { return false }
        return true
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        showMainWindow()
        // 已有隐藏主窗时返回 false，避免系统 / SwiftUI 再建一扇。
        return !hasPrimaryWindow
    }

    // MARK: - Window

    /// 主窗口打标后挂上关闭拦截，使红灯可走「关闭时最小化到托盘」。
    func registerPrimaryWindow(_ window: NSWindow) {
        closeInterceptor.install(on: window)
    }

    func showMainWindow() {
        if isSilentLaunchSession {
            endSilentLaunchSession(showWindows: true)
            return
        }
        if isHiddenOnClose {
            restoreHiddenWindows()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { PrimaryWindowRegistrar.isPrimary($0) })
            ?? NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) })
        {
            window.makeKeyAndOrderFront(nil)
            return
        }
        // WindowGroup 尚未建窗时，打开一个空的新窗场景由系统补齐。
        NSApp.sendAction(Selector(("newWindowForTab:")), to: nil, from: nil)
    }

    var isMainWindowVisible: Bool {
        NSApp.windows.contains { window in
            window.isVisible && window.canBecomeMain && !(window is NSPanel)
        }
    }

    private var hasPrimaryWindow: Bool {
        NSApp.windows.contains(where: PrimaryWindowRegistrar.isPrimary)
    }

    private func hidePrimaryWindowsOnClose() {
        isHiddenOnClose = true
        hidePrimaryWindows()
    }

    private func restoreHiddenWindows() {
        isHiddenOnClose = false
        if isSilentLaunchSession {
            endSilentLaunchSession(showWindows: true)
            return
        }
        showPrimaryWindows()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func beginSilentLaunchSession() {
        isSilentLaunchSession = true
        hidePrimaryWindows()
        // SwiftUI WindowGroup 可能稍晚才建窗，短暂拦截成为 key 的主窗口。
        windowBecomeKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            let window = notification.object as? NSWindow
            Task { @MainActor in
                guard self.isSilentLaunchSession else { return }
                guard let window,
                      PrimaryWindowRegistrar.isPrimary(window)
                        || (window.canBecomeMain && !(window is NSPanel))
                else { return }
                window.orderOut(nil)
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.hidePrimaryWindows()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.hidePrimaryWindows()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self, self.isSilentLaunchSession else { return }
            self.hidePrimaryWindows()
            if let observer = self.windowBecomeKeyObserver {
                NotificationCenter.default.removeObserver(observer)
                self.windowBecomeKeyObserver = nil
            }
        }
    }

    private func endSilentLaunchSession(showWindows: Bool) {
        isSilentLaunchSession = false
        isHiddenOnClose = false
        if let observer = windowBecomeKeyObserver {
            NotificationCenter.default.removeObserver(observer)
            windowBecomeKeyObserver = nil
        }
        guard showWindows else { return }
        showPrimaryWindows()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func hidePrimaryWindows() {
        for window in NSApp.windows {
            if PrimaryWindowRegistrar.isPrimary(window) {
                window.orderOut(nil)
                continue
            }
            // 主窗标记可能尚未写上：先藏可成为主窗口的 titled 窗，避免开机闪一下。
            guard window.canBecomeMain,
                  window.styleMask.contains(.titled),
                  !(window is NSPanel)
            else { continue }
            window.orderOut(nil)
        }
    }

    private func showPrimaryWindows() {
        let primaries = NSApp.windows.filter(PrimaryWindowRegistrar.isPrimary)
        if primaries.isEmpty {
            if let fallback = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
                fallback.makeKeyAndOrderFront(nil)
                return
            }
            NSApp.sendAction(Selector(("newWindowForTab:")), to: nil, from: nil)
            return
        }
        for (index, window) in primaries.enumerated() {
            if index == 0 {
                window.makeKeyAndOrderFront(nil)
            } else {
                window.close()
            }
        }
    }

    // MARK: - Frontmost tracking

    private func startTrackingFrontmostApp() {
        let center = NSWorkspace.shared.notificationCenter
        activationObserver = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication
            else { return }
            guard app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
            let captured = self
            Task { @MainActor in
                captured?.previousApp = app
            }
        }
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier
        {
            previousApp = front
        }
    }

    // MARK: - Auto rescan

    private func startWorkspaceWatcher() {
        let watcher = WorkspaceWatcher(
            shouldRescan: { [weak self] in
                guard let self, SettingsManager.shared.autoRescanOnAppChange else { return false }
                guard AccessibilityService.checkPermission() else { return false }
                // 用户正在看主窗口时不要刷列表；切到别的应用后可以刷新。
                if self.isMainWindowVisible, NSApp.isActive {
                    return false
                }
                return true
            },
            onRescan: { [weak self] in
                self?.startScan(rescan: true, notifyOnNewConflicts: true)
            }
        )
        watcher.start()
        workspaceWatcher = watcher
    }

    @objc private func handleRescan() {
        startScan(rescan: true)
    }

    /// 串行执行扫描请求，避免并发扫描导致徽章与结果不一致。
    private func startScan(rescan: Bool, notifyOnNewConflicts: Bool = false) {
        let previous = scanTask
        scanTask = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            if rescan {
                await scanner.rescan()
            } else {
                await scanner.scan()
            }
            statusBar.updateBadge(count: scanner.realConflictCount)

            if notifyOnNewConflicts,
               SettingsManager.shared.notifyOnNewConflicts,
               !(isMainWindowVisible && NSApp.isActive),
               !scanner.newConflicts.isEmpty
            {
                conflictNotifier.notify(newConflicts: scanner.newConflicts)
            }
        }
    }
}
