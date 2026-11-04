import AppKit
import SwiftUI

struct HowItWorksStep: View {
    var onContinue: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "keyboard")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)

            Text("HotkeyClash 如何工作")
                .font(.largeTitle)
                .bold()

            Text("HotkeyClash 收集 Mac 上的所有键盘快捷键，并标出它们互相冲突的地方。")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 14) {
                HowItWorksFeature(icon: "macwindow", text: "读取运行中应用的菜单栏快捷键")
                Divider()
                HowItWorksFeature(icon: "doc.text", text: "解析 Karabiner-Elements 与 skhd 配置文件")
                Divider()
                HowItWorksFeature(icon: "gearshape", text: "检查 macOS 内置系统快捷键")
                Divider()
                HowItWorksFeature(icon: "exclamationmark.triangle", text: "标记被多次声明占用的组合键")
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

            Button(action: onContinue) {
                Text("继续")
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Spacer()
                .frame(height: 30)
        }
        .padding(.horizontal, 40)
    }
}

struct HowItWorksFeature: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
                .accessibilityHidden(true)

            Text(text)
                .font(.body)
                .foregroundStyle(.primary)

            Spacer()
        }
    }
}
