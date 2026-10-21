import SwiftUI

/// The summary bar above the results: a one-glance verdict on the left, and the
/// Export / Rescan actions on the right.
///
/// The headline intentionally leads with *real* conflicts (the ones that actually
/// bite), and tucks the menu-overlap noise into the subhead. Most of those
/// overlaps are just every app sharing Cmd+C, so they shouldn't steal the spotlight.
struct ResultsHeader: View {
    @Binding var scope: ConflictScope
    let realConflictCount: Int
    let appOverlapCount: Int
    /// Real conflicts that weren't in the previous scan. Zero on the first scan and
    /// whenever a rescan surfaced nothing new; a capsule appears only when positive.
    let newConflictCount: Int
    let bindingCount: Int
    let scanDuration: TimeInterval
    let lastScanDate: Date?
    /// Whether the panel stays put when the user clicks into another app.
    @Binding var isPinned: Bool
    let onRescan: () -> Void
    let onExport: () -> Void

    /// Drives the "2m ago" text. Held here rather than read inline so the label
    /// keeps counting up while the panel sits open, instead of freezing at
    /// whatever it said when the view was built.
    @State private var now = Date()

    var body: some View {
        HStack(spacing: 8) {
            // Green check when there's nothing to worry about, orange warning when
            // there is. Color plus shape so it reads without relying on color alone.
            Image(systemName: realConflictCount > 0 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(realConflictCount > 0 ? .orange : .green)
                .scaledFont(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .scaledFont(.body, weight: .semibold)
                Text(subhead)
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
            }
            if newConflictCount > 0 {
                newBadge
            }
            Spacer()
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
            Toggle(isOn: $isPinned) {
                Label("保持面板打开", systemImage: isPinned ? "pin.fill" : "pin")
                    .labelStyle(.iconOnly)
            }
            .toggleStyle(.button)
            .controlSize(.small)
            .help(isPinned
                  ? "面板会保持打开，直到按下 Escape 或点击菜单栏图标"
                  : "点击其他应用时保持面板打开")
            Button("导出", systemImage: "square.and.arrow.up", action: onExport)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("将冲突列表导出为 Markdown 文件")
            Button("重新扫描", action: onRescan)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .task {
            // A slow heartbeat, and only while this header is on screen. The panel
            // is usually open for a few seconds, so this costs almost nothing.
            while !Task.isCancelled {
                try? await Task.sleep(for: ScanTimeFormatter.refreshInterval)
                guard !Task.isCancelled else { return }
                now = Date()
            }
        }
    }

    /// A small "N new" capsule that calls out conflicts a rescan just turned up, so
    /// the change registers without the user having to diff the list by eye. Only
    /// shown when there's something new; it isn't a permanent fixture of the header.
    private var newBadge: some View {
        Text(newConflictCount == 1 ? "1 个新增" : "\(newConflictCount) 个新增")
            .scaledFont(.callout, weight: .semibold)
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
        var text = "\(overlaps)，仅在应用聚焦时冲突 \u{00B7} 扫描了 \(bindingCount) 个快捷键，用时 \(String(format: "%.1f", scanDuration)) 秒"
        // Only ever absent on results that predate a completed scan, which the
        // header does not show anyway, but the type is honest about it.
        if let lastScanDate {
            text += " \u{00B7} \(ScanTimeFormatter.relativeDescription(since: lastScanDate, now: now))"
        }
        return text
    }
}
