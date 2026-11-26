import AppKit
import SwiftUI

struct GeneralSettingsTab: View {
    @Bindable private var settings = SettingsManager.shared
    @State private var hasAccessibility = false

    private let notifier = ConflictNotifier()

    private var notifyOnNewConflicts: Binding<Bool> {
        Binding(
            get: { settings.notifyOnNewConflicts },
            set: { wantsOn in
                guard wantsOn else {
                    settings.notifyOnNewConflicts = false
                    return
                }
                Task {
                    settings.notifyOnNewConflicts = await notifier.requestAuthorization()
                }
            }
        )
    }

    var body: some View {
        Form {
            Section("通用") {
                Toggle("登录时打开", isOn: $settings.launchAtLogin)

                Toggle("静默启动", isOn: $settings.silentLaunch)
                Text("启动时不弹出主窗口，只留在菜单栏；双击托盘图标或点击 Dock 再打开。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("关闭时最小化到托盘", isOn: $settings.closeMinimizesToTray)
                Text("点主窗口红灯关闭时只隐藏窗口，进程留在菜单栏；双击托盘图标或点击 Dock 再打开。⌘Q 仍会真正退出。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("启动时扫描", isOn: $settings.scanOnLaunch)
                Text("HotkeyClash 启动时自动扫描快捷键冲突")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("应用打开或退出时重新扫描", isOn: $settings.autoRescanOnAppChange)
                Text("保持结果与菜单栏计数最新。主窗口在前台时不会运行。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("出现新冲突时通知", isOn: notifyOnNewConflicts)
                    .disabled(!settings.autoRescanOnAppChange)
                Text("后台重新扫描发现此前没有的冲突时显示横幅。需要通知权限。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("外观") {
                Picker("文字大小", selection: $settings.panelTextSize) {
                    ForEach(PanelTextSize.allCases) { size in
                        Text(size.label).tag(size)
                    }
                }
                Text("主窗口文字大小。也可按 ⌘+、⌘- 或 ⌘0。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("扫描") {
                Toggle("运行中的应用", isOn: $settings.scanRunningApps)
                Text("已打开应用的菜单栏快捷键（需要辅助功能）")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("包含后台应用", isOn: $settings.includeBackgroundApps)
                    .disabled(!settings.scanRunningApps)
                Text("没有 Dock 图标的菜单栏应用，例如 Ollama")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("系统快捷键", isOn: $settings.scanSystemShortcuts)

                Toggle("配置文件", isOn: $settings.scanConfigFiles)
                Text("Karabiner、skhd、KM、BTT、Alfred、AltTab、中文输入法")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("辅助功能") {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        if hasAccessibility {
                            Label("已授予辅助功能权限", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Label("需要辅助功能权限", systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("HotkeyClash 需要辅助功能权限，才能读取运行中应用的菜单栏快捷键。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    if !hasAccessibility {
                        Button("请求权限") {
                            AccessibilityService.requestPermission()
                            hasAccessibility = AccessibilityService.checkPermission()
                            if hasAccessibility {
                                NotificationCenter.default.post(name: .triggerRescan, object: nil)
                            }
                        }
                    }
                }
            }

            Section("快捷键") {
                HotkeyRecorderView()
            }
        }
        .formStyle(.grouped)
        .onAppear {
            refreshAccessibility()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshAccessibility()
        }
        .task {
            guard !hasAccessibility else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let granted = AccessibilityService.checkPermission()
                if granted != hasAccessibility {
                    hasAccessibility = granted
                }
                if granted {
                    // 用户在系统弹窗里刚打开权限时立刻重扫，避免还要手动点「重新扫描」。
                    NotificationCenter.default.post(name: .triggerRescan, object: nil)
                    break
                }
            }
        }
    }

    private func refreshAccessibility() {
        let granted = AccessibilityService.checkPermission()
        if granted != hasAccessibility {
            hasAccessibility = granted
            if granted {
                NotificationCenter.default.post(name: .triggerRescan, object: nil)
            }
        }
    }
}
