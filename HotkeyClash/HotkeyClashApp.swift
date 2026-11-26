import SwiftUI

@main
struct HotkeyClashApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView(app: appDelegate)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .frame(minWidth: 900, minHeight: 600)
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {}

            CommandMenu("扫描") {
                Button("重新扫描") {
                    NotificationCenter.default.post(name: .triggerRescan, object: nil)
                }
                .keyboardShortcut("r", modifiers: [.command])
            }

            CommandMenu("显示") {
                Button("放大文字") {
                    adjustTextSize(step: +1)
                }
                .keyboardShortcut("+", modifiers: [.command])

                Button("缩小文字") {
                    adjustTextSize(step: -1)
                }
                .keyboardShortcut("-", modifiers: [.command])

                Button("默认文字大小") {
                    SettingsManager.shared.panelTextSize = .standard
                }
                .keyboardShortcut("0", modifiers: [.command])
            }
        }

        Settings {
            SettingsView()
                .environment(\.locale, Locale(identifier: "zh_CN"))
        }
    }

    private func adjustTextSize(step: Int) {
        let current = SettingsManager.shared.panelTextSize
        let next = step > 0 ? current.stepUp : current.stepDown
        if let next {
            SettingsManager.shared.panelTextSize = next
        }
    }
}
