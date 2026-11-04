import AppKit
import SwiftUI

struct AccessibilityStep: View {
    var onContinue: () -> Void

    @State private var granted = AccessibilityService.checkPermission()

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: granted ? "checkmark.shield.fill" : "lock.shield")
                .font(.system(size: 52))
                .foregroundStyle(granted ? .green : Color.accentColor)
                .accessibilityHidden(true)

            Text("启用辅助功能")
                .font(.largeTitle)
                .bold()

            Text("要读取运行中应用的菜单快捷键，macOS 需要你授予 HotkeyClash 辅助功能权限。配置文件和系统快捷键无需此权限即可扫描。")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 12) {
                AccessibilityStepRow(number: 1, text: "点击下方的“授予权限”")
                AccessibilityStepRow(number: 2, text: "在打开的列表中打开 HotkeyClash")
                AccessibilityStepRow(number: 3, text: "回到此处继续")
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                )
            .padding(.horizontal, 40)

            Spacer()

            if granted {
                Label("已授予辅助功能权限", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)

                Button(action: onContinue) {
                    Text("继续")
                        .frame(maxWidth: 200)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                Button(action: requestAccess) {
                    Text("授予权限")
                        .frame(maxWidth: 200)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button("暂时跳过", action: onContinue)
                    .buttonStyle(.plain)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()
                .frame(height: 30)
        }
        .padding(.horizontal, 40)
        .task {
            // Poll until granted so the step flips itself once the user toggles it
            // on in System Settings, without needing to return and click anything.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let current = AccessibilityService.checkPermission()
                if current != granted {
                    granted = current
                }
                if current {
                    break
                }
            }
        }
    }

    private func requestAccess() {
        AccessibilityService.requestPermission()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

struct AccessibilityStepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.accentColor.opacity(0.15)))

            Text(text)
                .font(.callout)
                .foregroundStyle(.primary)

            Spacer()
        }
    }
}
