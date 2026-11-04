import SwiftUI

/// 主窗口根视图：引导未完成时显示引导，完成后显示冲突扫描界面。
struct RootView: View {
    @Bindable var app: AppDelegate

    var body: some View {
        Group {
            if app.showOnboarding {
                OnboardingView {
                    app.finishOnboarding()
                }
            } else if app.isReady, let tester = app.shortcutTester {
                ConflictListView(scanner: app.scanner, tester: tester)
            } else {
                ProgressView("正在启动…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(nsColor: .windowBackgroundColor))
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .background(PrimaryWindowRegistrar())
    }
}
