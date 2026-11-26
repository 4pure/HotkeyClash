import AppKit
import SwiftUI

// The four "what should the panel show right now" states, grouped together since
// they're really one family: the placeholders the results view falls back to when
// there isn't a list of conflicts to show. Keeping them side by side makes the
// whole state machine easy to read in one place.

// MARK: - Idle

/// Before the first scan. A friendly nudge plus the big Scan button.
struct IdleView: View {
    let onScan: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "keyboard")
                .scaledFont(size: 40)
                .foregroundStyle(.secondary)
            Text("查找快捷键冲突")
                .scaledFont(.headline)
            Text("扫描运行中的应用、配置文件和系统快捷键，找出重叠的组合键。")
                .scaledFont(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button {
                onScan()
            } label: {
                Text("扫描")
                    .scaledFont(.headline)
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            // Set expectations up front so the permission prompt isn't a surprise.
            Text("读取应用菜单快捷键需要辅助功能权限。")
                .scaledFont(.callout)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .padding()
    }
}

// MARK: - Scanning

/// While a scan is in flight. Just a spinner and the current step.
struct ScanningView: View {
    let progress: String

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .controlSize(.large)
            Text(progress)
                .scaledFont(.body)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
    }
}

// MARK: - Empty Results

/// The happy ending: scan finished and found nothing clashing. Rare, but nice
/// when it happens.
struct EmptyResultsView: View {
    let bindingCount: Int
    let scanDuration: TimeInterval
    let onRescan: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            ContentUnavailableView(
                "未发现冲突",
                systemImage: "checkmark.circle",
                description: Text(
                    "全部 \(bindingCount) 个快捷键均不冲突。扫描用时 \(String(format: "%.1f", scanDuration)) 秒。"
                )
            )
            Button("重新扫描", action: onRescan)
                .buttonStyle(.bordered)
            Spacer()
        }
        .padding()
    }
}

// MARK: - Error

/// Something went wrong, usually a missing Accessibility grant.
struct ErrorView: View {
    let message: String
    let onRetry: () -> Void

    private var isAccessibilityError: Bool {
        message.contains("辅助功能") || message.lowercased().contains("accessibility")
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .scaledFont(size: 40)
                .foregroundStyle(.orange)
            Text("扫描失败")
                .scaledFont(.headline)
            Text(message)
                .scaledFont(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            if isAccessibilityError {
                Button("请求辅助功能权限") {
                    AccessibilityService.requestPermission()
                    if AccessibilityService.checkPermission() {
                        NotificationCenter.default.post(name: .triggerRescan, object: nil)
                    }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("重试", action: onRetry)
                    .buttonStyle(.bordered)
            }
            Spacer()
        }
        .padding()
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard isAccessibilityError, AccessibilityService.checkPermission() else { return }
            NotificationCenter.default.post(name: .triggerRescan, object: nil)
        }
        .task(id: message) {
            guard isAccessibilityError else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if AccessibilityService.checkPermission() {
                    NotificationCenter.default.post(name: .triggerRescan, object: nil)
                    return
                }
            }
        }
    }
}
