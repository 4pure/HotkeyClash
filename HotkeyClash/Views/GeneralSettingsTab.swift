import SwiftUI

struct GeneralSettingsTab: View {
    @State private var hasAccessibility = false
    private var settings: SettingsManager {
        .shared
    }

    private let notifier = ConflictNotifier()

    /// Turning this on asks for notification permission first, and only sticks if
    /// it's granted. Off is unconditional. Written as a custom binding rather than
    /// `Bindable` so the permission request rides the same tap that flips the switch.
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

    /// Same shape as the pin in the panel: the setting alone is not enough, an
    /// open panel has to be told to resize to match.
    private var panelTextSize: Binding<PanelTextSize> {
        Binding(
            get: { settings.panelTextSize },
            set: { size in
                settings.panelTextSize = size
                NotificationCenter.default.post(name: .panelTextSizeChanged, object: nil)
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SettingsCard(title: "通用") {
                    SettingsRow {
                        Text("登录时打开")
                        Spacer()
                        Toggle("登录时打开", isOn: Bindable(settings).launchAtLogin)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    SettingsRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("启动时扫描")
                            Text("HotkeyClash 启动时自动扫描快捷键冲突")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("启动时扫描", isOn: Bindable(settings).scanOnLaunch)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    SettingsRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("应用打开或退出时重新扫描")
                            Text("保持结果与菜单栏计数最新。面板打开时不会运行。")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("应用打开或退出时重新扫描", isOn: Bindable(settings).autoRescanOnAppChange)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    SettingsRow(showDivider: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("出现新冲突时通知")
                            Text("后台重新扫描发现此前没有的冲突时显示横幅。需要通知权限。")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("出现新冲突时通知", isOn: notifyOnNewConflicts)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .disabled(!settings.autoRescanOnAppChange)
                    }
                }

                SettingsCard(title: "外观") {
                    SettingsRow(showDivider: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("文字大小")
                            Text("结果面板中的文字大小。面板打开时也可按 Cmd+Plus、Cmd+Minus 或 Cmd+0。")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("文字大小", selection: panelTextSize) {
                            ForEach(PanelTextSize.allCases) { size in
                                Text(size.label).tag(size)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .fixedSize()
                    }
                }

                SettingsCard(title: "扫描") {
                    SettingsRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("运行中的应用")
                            Text("已打开应用的菜单栏快捷键（需要辅助功能）")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("运行中的应用", isOn: Bindable(settings).scanRunningApps)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    SettingsRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("包含后台应用")
                            Text("没有 Dock 图标的菜单栏应用，例如 Ollama")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("包含后台应用", isOn: Bindable(settings).includeBackgroundApps)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .disabled(!settings.scanRunningApps)
                    }
                    SettingsRow {
                        Text("系统快捷键")
                        Spacer()
                        Toggle("系统快捷键", isOn: Bindable(settings).scanSystemShortcuts)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    SettingsRow(showDivider: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("配置文件")
                            Text("Karabiner、skhd、KM、BTT、Alfred、AltTab、中文输入法")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("配置文件", isOn: Bindable(settings).scanConfigFiles)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                }

                SettingsCard(title: "辅助功能") {
                    if hasAccessibility {
                        SettingsRow(showDivider: false) {
                            Label("已授予辅助功能权限", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Spacer()
                        }
                    } else {
                        SettingsRow(showDivider: false) {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("需要辅助功能权限", systemImage: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                                Text("HotkeyClash 需要辅助功能权限，才能读取运行中应用的菜单栏快捷键。")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text("系统设置 > 隐私与安全性 > 辅助功能 > 启用 HotkeyClash")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Button("打开系统设置") {
                                    if let url =
                                        URL(
                                            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                                        )
                                    {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .controlSize(.small)
                            }
                        }
                    }
                }

                SettingsCard(title: "快捷键") {
                    SettingsRow(showDivider: false) {
                        Text("全局快捷键")
                        Spacer()
                        HotkeyRecorderView()
                    }
                }
            }
            .padding(20)
        }
        .background(Color("BrandBackground"))
        .onAppear {
            hasAccessibility = AccessibilityService.checkPermission()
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
                    break
                }
            }
        }
    }
}
