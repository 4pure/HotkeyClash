import SwiftUI

struct AboutSettingsTab: View {
    var body: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .frame(width: 72, height: 72)
                            .accessibilityHidden(true)

                        Text("HotkeyClash")
                            .font(.title2.bold())

                        Text(
                            "版本 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        Text("找出键盘快捷键互相冲突的地方。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }

            Section("许可证") {
                HStack {
                    Text("GPL-2.0")
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let url = URL(string: "https://www.gnu.org/licenses/old-licenses/gpl-2.0.html") {
                        Link("查看许可证", destination: url)
                    }
                }
            }

            Section("Wunderlandmedia 的其他作品") {
                LabeledContent {
                    if let url = URL(string: "https://quietclip.app") {
                        Link("网站", destination: url)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("QuietClip")
                        Text("注重隐私的剪贴板管理工具")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent {
                    if let url = URL(string: "https://wundertype.com") {
                        Link("网站", destination: url)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WunderType")
                        Text("面向 macOS 的 AI 文本校正")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("支持开发") {
                HStack {
                    Text("HotkeyClash 免费且开源。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let url = URL(string: "https://github.com/sponsors/wunderlandmedia") {
                        Link("GitHub Sponsors", destination: url)
                    }
                }
            }

            Section {
                HStack(spacing: 4) {
                    Text("由")
                        .foregroundStyle(.secondary)
                    if let url = URL(string: "https://wunderlandmedia.com") {
                        Link("Wunderlandmedia", destination: url)
                    }
                    Text("制作 ·")
                        .foregroundStyle(.secondary)
                    if let url = URL(string: "https://hotkeyclash.com") {
                        Link("网站", destination: url)
                    }
                }
                .font(.caption)
            }
        }
        .formStyle(.grouped)
    }
}
