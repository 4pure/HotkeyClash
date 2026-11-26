import SwiftUI

/// 工具栏摘要：真实冲突数、范围筛选、导出与重新扫描。
struct ResultsHeader: View {
    @Binding var scope: ConflictScope
    let realConflictCount: Int
    let appOverlapCount: Int
    let newConflictCount: Int
    let bindingCount: Int
    let scanDuration: TimeInterval
    let lastScanDate: Date?
    let onRescan: () -> Void
    let onExport: () -> Void

    @State private var now = Date()

    var body: some View {
        HStack(spacing: 10) {
            Image(
                systemName: realConflictCount > 0
                    ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
            )
            .foregroundStyle(realConflictCount > 0 ? .orange : .green)
            .scaledFont(.body)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(headline)
                        .scaledFont(.body, weight: .semibold)
                    if newConflictCount > 0 {
                        newBadge
                    }
                }
                Text(subhead)
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            Picker("显示", selection: $scope) {
                ForEach(ConflictScope.allCases) { scope in
                    Text(scope.label).tag(scope)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
            .help("选择列表显示哪些冲突")

            Button("导出", systemImage: "square.and.arrow.up", action: onExport)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("将冲突列表导出为 Markdown 文件")

            Button("重新扫描", action: onRescan)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: ScanTimeFormatter.refreshInterval)
                guard !Task.isCancelled else { return }
                now = Date()
            }
        }
    }

    private var newBadge: some View {
        Text(newConflictCount == 1 ? "1 个新增" : "\(newConflictCount) 个新增")
            .scaledFont(.caption2, weight: .semibold)
            .foregroundStyle(.orange)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(.orange.opacity(0.15), in: Capsule())
            .help("自上次扫描以来新出现的冲突")
    }

    private var headline: String {
        guard realConflictCount > 0 else { return "无始终生效的冲突" }
        return "\(realConflictCount) 个真实冲突"
    }

    private var subhead: String {
        let overlaps = "\(appOverlapCount) 个菜单重叠"
        var text = "\(overlaps) · 扫描了 \(bindingCount) 个快捷键，用时 \(String(format: "%.1f", scanDuration)) 秒"
        if let lastScanDate {
            text += " · \(ScanTimeFormatter.relativeDescription(since: lastScanDate, now: now))"
        }
        return text
    }
}
