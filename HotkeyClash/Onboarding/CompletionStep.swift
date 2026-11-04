import SwiftUI

struct CompletionStep: View {
    var onFinish: () -> Void

    private var settings: SettingsManager {
        .shared
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.green)
                .accessibilityHidden(true)

            Text("一切就绪")
                .font(.largeTitle)
                .bold()

            VStack(alignment: .leading, spacing: 12) {
                SummaryRow(
                    label: "打开快捷键",
                    value: settings.globalShortcutEnabled
                        ? ShortcutFormatter.displayString(
                            keyCode: settings.globalShortcutKeyCode,
                            carbonModifiers: settings.globalShortcutModifiers
                        )
                        : "无"
                )
                SummaryRow(
                    label: "辅助功能",
                    value: AccessibilityService.checkPermission() ? "已授予" : "未授予"
                )
            }
            .padding(20)
            .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 60)

            Divider()
                .padding(.horizontal, 80)

            VStack(spacing: 8) {
                Text("快速入门")
                    .font(.headline)

                VStack(alignment: .leading, spacing: 6) {
                    Label("在主窗口中点击“扫描”查找冲突", systemImage: "1.circle")
                    Label("从侧栏选择一个冲突查看详情", systemImage: "2.circle")
                    Label("也可从菜单栏图标或全局快捷键唤起窗口", systemImage: "3.circle")
                }
            }

            Spacer()

            Button(action: onFinish) {
                Text("开始使用 HotkeyClash")
                    .frame(maxWidth: 240)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.bottom, 30)
        }
    }
}
