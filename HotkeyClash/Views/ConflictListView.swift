import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// 主窗口内容：扫描结果的侧栏 + 详情分栏。
struct ConflictListView: View {
    var scanner: ShortcutScanner
    var tester: ShortcutTester

    @State private var selectedID: Conflict.ID?
    @State private var debouncedQuery = ""
    @State private var scope: ConflictScope = .all
    @State private var searchIndex: [Conflict.ID: [String]] = [:]
    @FocusState private var sidebarFocused: Bool
    @Bindable private var settings = SettingsManager.shared

    private static let searchDebounce = Duration.milliseconds(250)

    private var rankedConflicts: [Conflict] {
        scanner.rankedConflicts
    }

    private var filteredConflicts: [Conflict] {
        let scoped = scope == .all ? rankedConflicts : rankedConflicts.filter { scope.matches($0) }
        let tokens = debouncedQuery.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return scoped }
        return scoped.filter { conflict in
            guard let words = searchIndex[conflict.id] else { return false }
            return tokens.allSatisfy { token in words.contains { $0.hasPrefix(token) } }
        }
    }

    private var selectedConflict: Conflict? {
        rankedConflicts.first { $0.id == selectedID }
    }

    var body: some View {
        Group {
            switch scanner.state {
            case .idle:
                IdleView(onScan: { Task { await scanner.scan() } })
            case let .scanning(progress):
                ScanningView(progress: progress)
            case .completed:
                if scanner.conflicts.isEmpty {
                    EmptyResultsView(
                        bindingCount: scanner.allBindings.count,
                        scanDuration: scanner.scanDuration,
                        onRescan: { Task { await scanner.rescan() } }
                    )
                } else {
                    resultsSplitView
                }
            case let .error(message):
                ErrorView(message: message, onRetry: { Task { await scanner.scan() } })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.panelTextScale, settings.panelTextSize.scale)
        .onChange(of: scanner.conflicts, initial: true) {
            rebuildSearchIndex()
        }
        .onChange(of: selectedID) {
            tester.cancelIfListening()
        }
        .onChange(of: filteredConflicts) {
            if selectedID == nil || !filteredConflicts.contains(where: { $0.id == selectedID }) {
                selectedID = filteredConflicts.first?.id
            }
        }
    }

    private var resultsSplitView: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                ConflictSearchField(query: $debouncedQuery, debounce: Self.searchDebounce)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                Divider()
                sidebarList
            }
            .navigationSplitViewColumnWidth(
                min: 240,
                ideal: settings.panelTextSize.sidebarWidth,
                max: 480
            )
        } detail: {
            VStack(spacing: 0) {
                ResultsHeader(
                    scope: $scope,
                    realConflictCount: scanner.realConflictCount,
                    appOverlapCount: scanner.appOverlapCount,
                    newConflictCount: scanner.newConflicts.count,
                    bindingCount: scanner.allBindings.count,
                    scanDuration: scanner.scanDuration,
                    lastScanDate: scanner.lastScanDate,
                    onRescan: {
                        selectedID = nil
                        debouncedQuery = ""
                        Task { await scanner.rescan() }
                    },
                    onExport: exportReport
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                Divider()
                ConflictDetailPane(conflict: selectedConflict, tester: tester)
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("")
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebarList: some View {
        Group {
            if filteredConflicts.isEmpty {
                if debouncedQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView(scope.emptyMessage, systemImage: "checkmark.circle")
                } else if let combo = ComboLookup.parse(debouncedQuery) {
                    ComboLookupView(
                        displayString: ShortcutFormatter.displayString(
                            keyCode: UInt32(combo.keyCode),
                            modifiers: combo.modifiers
                        ),
                        owners: ComboLookup.owners(
                            keyCode: combo.keyCode,
                            modifiers: combo.modifiers,
                            in: scanner.allBindings
                        )
                    )
                } else {
                    ContentUnavailableView {
                        Label("没有与“\(debouncedQuery)”匹配的冲突", systemImage: "magnifyingglass")
                    } description: {
                        Text("此列表只显示冲突，而非 Mac 上的全部快捷键。没有其他声明占用的快捷键不会出现在这里。")
                    }
                }
            } else {
                List(filteredConflicts, selection: $selectedID) { conflict in
                    ConflictRow(conflict: conflict)
                        .tag(conflict.id)
                        .listRowInsets(EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8))
                }
                .listStyle(.sidebar)
                .focused($sidebarFocused)
                .onAppear { sidebarFocused = true }
            }
        }
    }

    private func rebuildSearchIndex() {
        var index: [Conflict.ID: [String]] = [:]
        for conflict in scanner.conflicts {
            var words = conflict.searchableText.split(separator: " ").map(String.init)
            for binding in conflict.bindings {
                words += tokenize(binding.ownerName)
                words += tokenize(binding.action)
            }
            index[conflict.id] = words
        }
        searchIndex = index
    }

    private func tokenize(_ text: String) -> [String] {
        text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }

    private func exportReport() {
        let markdown = ConflictReport.markdown(
            conflicts: rankedConflicts,
            bindingCount: scanner.allBindings.count,
            scanDuration: scanner.scanDuration
        )
        let panel = NSSavePanel()
        panel.title = "导出冲突报告"
        panel.nameFieldStringValue = "HotkeyClash-Conflicts.md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.canCreateDirectories = true
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try markdown.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                NSLog("HotkeyClash: export failed: \(error)")
            }
        }
    }
}
