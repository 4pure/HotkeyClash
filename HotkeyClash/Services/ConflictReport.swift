import Foundation

/// Builds a shareable Markdown report of detected shortcut conflicts.
///
/// Pure value-in, string-out so it stays testable and free of UI concerns.
/// The view layer only handles the save panel and writing the result to disk.
enum ConflictReport {
    /// Renders the full conflict list as Markdown, grouped into real conflicts
    /// (always-on) and menu overlaps (focus-dependent), mirroring the on-screen
    /// ranking. Pass `rankedConflicts` so the report order matches the sidebar.
    static func markdown(
        conflicts: [Conflict],
        bindingCount: Int,
        scanDuration: TimeInterval,
        generatedAt: Date = .now
    ) -> String {
        let real = conflicts.filter { $0.category == .realConflict }
        let overlaps = conflicts.filter { $0.category == .appOverlap }

        var lines: [String] = []
        lines.append("# HotkeyClash 冲突报告")
        lines.append("")
        lines.append("生成于 \(dateFormatter.string(from: generatedAt))")
        lines.append("")
        lines.append(
            summaryLine(
                real: real.count,
                overlaps: overlaps.count,
                bindingCount: bindingCount,
                scanDuration: scanDuration
            )
        )
        lines.append("")

        if real.isEmpty, overlaps.isEmpty {
            lines.append("未发现冲突。")
            lines.append("")
            return lines.joined(separator: "\n")
        }

        if !real.isEmpty {
            lines.append("## 真实冲突")
            lines.append("")
            lines.append("这些冲突涉及始终生效的全局或系统快捷键，因此无论哪个应用在前台都会冲突。")
            lines.append("")
            for conflict in real {
                lines += section(for: conflict)
            }
        }

        if !overlaps.isEmpty {
            lines.append("## 菜单重叠")
            lines.append("")
            lines.append("这些是共享同一组合键的应用菜单快捷键。各自仅在对应应用聚焦时触发，实际中很少真正冲突。")
            lines.append("")
            for conflict in overlaps {
                lines += section(for: conflict)
            }
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Sections

    private static func section(for conflict: Conflict) -> [String] {
        var lines: [String] = []
        let count = conflict.bindings.count
        lines.append("### \(conflict.displayString)  (\(count) 个应用)")
        lines.append("")
        lines.append("严重程度：\(severityText(conflict.severity))")
        lines.append("")
        if let verdict = conflict.likelyWinner {
            lines.append("\(winnerHeadline(verdict))：\(verdict.summary)")
            lines.append("")
        }
        for binding in sortedBindings(conflict.bindings) {
            let layer = HotkeyLayer.classify(binding)
            lines
                .append(
                    "- **\(binding.ownerName)** (\(sourceLabel(binding.source)), \(layer.label)): \(binding.action)"
                )
        }
        lines.append("")
        return lines
    }

    private static func summaryLine(
        real: Int, overlaps: Int, bindingCount: Int, scanDuration: TimeInterval
    ) -> String {
        let realText = "\(real) 个真实冲突"
        let overlapText = "\(overlaps) 个菜单重叠"
        let duration = String(format: "%.1f", scanDuration)
        return "扫描了 \(bindingCount) 个快捷键，用时 \(duration) 秒。发现 \(realText) 和 \(overlapText)。"
    }

    // MARK: - Labels

    /// Mirrors `ConflictDetailView`'s ordering: earliest hook in the event stack
    /// first, with apps alphabetical inside a layer.
    private static func sortedBindings(_ bindings: [HotkeyBinding]) -> [HotkeyBinding] {
        bindings.sorted { lhs, rhs in
            let lhsLayer = HotkeyLayer.classify(lhs)
            let rhsLayer = HotkeyLayer.classify(rhs)
            if lhsLayer != rhsLayer {
                return lhsLayer < rhsLayer
            }
            return lhs.ownerName < rhs.ownerName
        }
    }

    private static func winnerHeadline(_ verdict: LikelyWinner) -> String {
        switch verdict {
        case .likely: "可能胜出"
        case .tied: "难分高下"
        case .focusDependent: "互不竞争"
        }
    }

    private static func severityText(_ severity: Conflict.Severity) -> String {
        switch severity {
        case .definite: "确定冲突（多个全局快捷键占用同一按键）"
        case .potential: "潜在冲突（不同应用的菜单快捷键重叠）"
        }
    }

    private static func sourceLabel(_ source: HotkeyBinding.BindingSource) -> String {
        switch source {
        case .menuBar: "菜单栏"
        case .configFile: "配置文件"
        case .systemShortcut: "系统"
        case .globalHotkey: "全局快捷键"
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
