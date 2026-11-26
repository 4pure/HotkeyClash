import AppKit
@testable import HotkeyClash
import Testing

/// Tests for the Markdown export. The report is what users share in bug reports,
/// so its structure (sections, severity, per-app lines) is locked down here.
@Suite("Conflict report")
struct ConflictReportTests {
    // MARK: - Helpers

    private func binding(
        keyCode: UInt16 = 0x0C, // Q
        modifiers: NSEvent.ModifierFlags = [.command],
        owner: String,
        action: String = "Action",
        source: HotkeyBinding.BindingSource
    ) -> HotkeyBinding {
        HotkeyBinding(
            keyCode: keyCode,
            modifiers: modifiers,
            ownerName: owner,
            ownerBundleID: nil,
            action: action,
            source: source
        )
    }

    private func conflict(_ bindings: [HotkeyBinding]) -> Conflict {
        Conflict(
            keyCode: bindings[0].keyCode, modifiers: bindings[0].normalizedModifiers, bindings: bindings
        )
    }

    // MARK: - Empty

    @Test("Empty scan reports no conflicts")
    func emptyReport() {
        let md = ConflictReport.markdown(conflicts: [], bindingCount: 120, scanDuration: 0.4)
        #expect(md.contains("# HotkeyClash 冲突报告"))
        #expect(md.contains("未发现冲突。"))
        #expect(md.contains("扫描了 120 个快捷键"))
        #expect(!md.contains("## 真实冲突"))
    }

    // MARK: - Sections

    @Test("Real conflicts and menu overlaps land in their own sections")
    func sectionsByCategory() {
        let real = conflict([
            binding(owner: "skhd", source: .configFile),
            binding(owner: "System", action: "Spotlight", source: .systemShortcut),
        ])
        let overlap = conflict([
            binding(keyCode: 0x08, owner: "Safari", action: "Copy", source: .menuBar),
            binding(keyCode: 0x08, owner: "Notes", action: "Copy", source: .menuBar),
        ])

        let md = ConflictReport.markdown(
            conflicts: [real, overlap], bindingCount: 50, scanDuration: 1.0
        )

        #expect(md.contains("## 真实冲突"))
        #expect(md.contains("## 菜单重叠"))
        #expect(md.contains("发现 1 个真实冲突 和 1 个菜单重叠。"))
        #expect(md.contains("确定冲突"))
    }

    @Test("Each binding renders an app, source label, and action")
    func bindingLines() {
        let c = conflict([
            binding(owner: "skhd", action: "Focus left", source: .configFile),
            binding(owner: "System", action: "Mission Control", source: .systemShortcut),
        ])

        let md = ConflictReport.markdown(conflicts: [c], bindingCount: 2, scanDuration: 0.1)

        #expect(md.contains("**System** (系统, 系统): Mission Control"))
        #expect(md.contains("**skhd** (配置文件, 事件监听): Focus left"))
    }

    @Test("Each conflict carries its likely-winner verdict")
    func winnerVerdict() {
        let clear = conflict([
            binding(owner: "skhd", action: "Focus left", source: .configFile),
            binding(owner: "macOS", action: "Mission Control", source: .systemShortcut),
        ])
        let overlap = conflict([
            binding(keyCode: 0x08, owner: "Safari", action: "Copy", source: .menuBar),
            binding(keyCode: 0x08, owner: "Notes", action: "Copy", source: .menuBar),
        ])

        let md = ConflictReport.markdown(
            conflicts: [clear, overlap], bindingCount: 4, scanDuration: 0.2
        )

        #expect(md.contains("可能胜出：skhd 最有可能胜出。"))
        #expect(md.contains("互不竞争：哪个应用在前台，哪个就胜出。"))
    }

    @Test("Report avoids em dashes per project convention")
    func noEmDashes() {
        let c = conflict([
            binding(owner: "skhd", source: .configFile),
            binding(owner: "System", source: .systemShortcut),
        ])
        let md = ConflictReport.markdown(conflicts: [c], bindingCount: 2, scanDuration: 0.1)
        #expect(!md.contains("\u{2014}"))
    }
}
