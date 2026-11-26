import AppKit
import SwiftUI

struct WelcomeStep: View {
    var onGetStarted: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 120)
                .accessibilityHidden(true)

            Text("欢迎使用 HotkeyClash")
                .font(.largeTitle)
                .bold()

            Text("找出键盘快捷键互相冲突的地方。\nHotkeyClash 会扫描应用、配置文件和系统快捷键中的冲突。")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            Spacer()

            Button(action: onGetStarted) {
                Text("开始使用")
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Spacer()
                .frame(height: 40)
        }
        .padding(.horizontal, 40)
    }
}
