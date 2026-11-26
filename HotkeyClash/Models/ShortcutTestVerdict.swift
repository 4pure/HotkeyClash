import AppKit

/// What a live shortcut test proved, in plain language.
///
/// `LikelyWinner` reasons from config files and guesses. This reasons from a real
/// keypress, so where the two disagree, this one is the more trustworthy of the
/// pair. It still has blind spots and names them: once a key gets past the event
/// tap layer, a macOS system shortcut or a Carbon global hotkey can swallow it
/// without leaving anything an outside observer could ever see. Saying so is the
/// whole point. A confident wrong answer here would be worse than the guess it
/// was meant to replace.
nonisolated enum ShortcutTestVerdict: Equatable {
    /// How we know an app got the key. Coming to the front is strong evidence;
    /// already being in front is circumstantial, and the copy says so.
    enum Evidence: Equatable {
        case cameToFront
        case alreadyFrontmost
    }

    /// Drives the tint and icon. Confirmed means we watched it happen, informative
    /// means we learned something real but short of proof, inconclusive means the
    /// key vanished somewhere no observer can follow.
    enum Tone: Equatable {
        case confirmed
        case informative
        case inconclusive
    }

    /// An event tap consumed the key. Candidates are the tools from the last scan
    /// that hook that layer with this combo, which may be one, several, or none.
    case swallowedByTap(candidates: [String])
    /// An app that claims this combo appears to have received it.
    case reachedApp(binding: HotkeyBinding, evidence: Evidence)
    /// An app clearly reacted, but the scan has no record of it claiming this combo.
    case unregisteredApp(name: String)
    /// The key survived every event tap and nothing visible happened afterwards.
    case survivedUnclaimed(ruledOut: [String])
    /// What reached macOS was not the combo under test, so something rewrote it
    /// below the OS.
    case rewritten(expected: String, observed: String, driverName: String?)
    /// The listen window closed without a single keypress arriving.
    case nothingSeen

    // MARK: - Evaluation

    /// Turns one observation into a verdict, read against what the scan already knew.
    ///
    /// Pass `nil` for `result` when the listen window timed out. Everything else
    /// here is value in, string out, which is why the copy can be unit tested.
    ///
    /// Main actor only for one reason: naming the combo that was expected means
    /// asking `ShortcutFormatter`, which is isolated. Nothing else in here cares.
    @MainActor
    static func evaluate(
        result: ShortcutTestResult?,
        bindings: [HotkeyBinding],
        expectedKeyCode: UInt16,
        expectedModifiers: NSEvent.ModifierFlags
    ) -> ShortcutTestVerdict {
        guard let result else { return .nothingSeen }

        let expected = expectedModifiers.intersection([.command, .option, .shift, .control])
        guard result.keyCode == expectedKeyCode, result.normalizedModifiers == expected else {
            return .rewritten(
                expected: display(keyCode: expectedKeyCode, modifiers: expected),
                observed: result.displayString,
                driverName: bindings.first { HotkeyLayer.classify($0) == .driver }?.ownerName
            )
        }

        let tapTools = uniqueNames(bindings.filter { HotkeyLayer.classify($0) == .eventTap })

        switch result.tapOutcome {
        case .swallowedByEventTap:
            return .swallowedByTap(candidates: tapTools)

        case .survivedTapLayer:
            if let activated = result.activatedApp {
                if let match = binding(in: bindings, matching: activated) {
                    return .reachedApp(binding: match, evidence: .cameToFront)
                }
                return .unregisteredApp(name: activated.name)
            }
            // Nothing came to the front. A menu shortcut would not make anything
            // appear, so the app that was already there is the next best candidate.
            if let front = result.frontmostApp,
               let match = bindings.first(where: { $0.source == .menuBar && matches($0, front) })
            {
                return .reachedApp(binding: match, evidence: .alreadyFrontmost)
            }
            return .survivedUnclaimed(ruledOut: tapTools)
        }
    }

    // MARK: - Copy

    var headline: String {
        switch self {
        case let .swallowedByTap(candidates):
            candidates.count == 1 ? "\(candidates[0]) 截获了按键" : "事件监听截获了按键"
        case let .reachedApp(binding, _):
            "\(binding.ownerName) 收到了按键"
        case let .unregisteredApp(name):
            "\(name) 截获了按键"
        case .survivedUnclaimed:
            "未见明确胜出方"
        case .rewritten:
            "按键先被改写"
        case .nothingSeen:
            "监听器未收到按键"
        }
    }

    var summary: String {
        switch self {
        case let .swallowedByTap(candidates):
            swallowedSummary(candidates: candidates)

        case let .reachedApp(binding, .cameToFront):
            "按下后 \(binding.ownerName) 立即来到前台，且它确实声明占用了此组合键。事件监听层没有吞掉按键，因此在外部观察所能达到的范围内，这已接近确认结果。"

        case let .reachedApp(binding, .alreadyFrontmost):
            "没有事件监听截获按键，也没有应用来到前台。\(binding.ownerName) 已在前台，且菜单中有此组合键，因此最可能已触发。macOS 系统快捷键也可能静默截获，这一点系统外无法观测。"

        case let .unregisteredApp(name):
            "按下后 \(name) 立即来到前台，但上次扫描没有记录它占用此组合键。可能是它在 HotkeyClash 读不到的地方注册了快捷键，也可能只是因其他原因切换到前台。"

        case let .survivedUnclaimed(ruledOut):
            unclaimedSummary(ruledOut: ruledOut)

        case let .rewritten(expected, observed, driverName):
            rewrittenSummary(expected: expected, observed: observed, driverName: driverName)

        case .nothingSeen:
            "HotkeyClash 已在监听，但完全没有收到按键。如果你确实按下了该组合键，说明有东西在事件监听层之下拦截了它，实际中通常是键盘驱动重映射。如果没有按下，请再测一次。"
        }
    }

    /// The binding the observation points at, when it points at exactly one. Used
    /// to mark the row in the list, so it stays nil for every hedged verdict.
    var confirmedBindingID: UUID? {
        if case let .reachedApp(binding, _) = self {
            return binding.id
        }
        return nil
    }

    var tone: Tone {
        switch self {
        case let .swallowedByTap(candidates):
            candidates.count == 1 ? .confirmed : .informative
        case .reachedApp(_, .cameToFront):
            .confirmed
        case .reachedApp(_, .alreadyFrontmost), .unregisteredApp, .rewritten:
            .informative
        case .survivedUnclaimed, .nothingSeen:
            .inconclusive
        }
    }

    var iconName: String {
        switch self {
        case .swallowedByTap: "bolt.horizontal.circle"
        case .reachedApp: "checkmark.seal"
        case .unregisteredApp: "questionmark.app"
        case .survivedUnclaimed: "eye.slash"
        case .rewritten: "arrow.triangle.swap"
        case .nothingSeen: "questionmark.circle"
        }
    }

    // MARK: - Copy helpers

    private func swallowedSummary(candidates: [String]) -> String {
        let observed = "按键到达了 HotkeyClash 的第一层监听器，却没有到达第二层，因此途中被事件监听吞掉了。"
        switch candidates.count {
        case 0:
            return "\(observed) 上次扫描中没有任何工具在该层声明此组合键，因此截获者是 HotkeyClash 读不到配置的工具。"
        case 1:
            return "\(observed) \(candidates[0]) 是扫描结果中唯一在该层挂钩此组合键的工具，因此几乎可以肯定是它持有该按键。"
        default:
            return "\(observed) \(Self.joined(candidates)) 都在该层挂钩了此组合键，而监听链不会记录究竟是哪一个生效。"
        }
    }

    private func unclaimedSummary(ruledOut: [String]) -> String {
        var text = "按键穿过了所有事件监听，也没有应用来到前台暴露胜出方。此后 macOS 系统快捷键或 Carbon 全局快捷键可以静默截获，系统外无法追踪。"
        if !ruledOut.isEmpty {
            text += " 可以确定的是 \(Self.joined(ruledOut)) 没有截获。"
        }
        return text
    }

    private func rewrittenSummary(expected: String, observed: String, driverName: String?) -> String {
        var text = "你按下了某个组合键，但到达 macOS 的是 \(observed) 而不是 \(expected)。这说明它在操作系统之下被改写了"
        if let driverName {
            text += "，而这正是 \(driverName) 的行为。"
        } else {
            text += "，就像 Karabiner-Elements 这类虚拟键盘驱动会做的那样。"
        }
        text += " 建议再按一次，排除误触后再下结论。"
        return text
    }

    // MARK: - Matching

    /// Bundle ID where both sides have one, name otherwise. Config-file bindings
    /// often have no bundle ID, so the name fallback earns its keep.
    private static func matches(_ binding: HotkeyBinding, _ app: ShortcutTestResult.App) -> Bool {
        if let bundleID = binding.ownerBundleID, let appBundleID = app.bundleID {
            return bundleID == appBundleID
        }
        return binding.ownerName == app.name
    }

    private static func binding(in bindings: [HotkeyBinding], matching app: ShortcutTestResult.App)
        -> HotkeyBinding?
    {
        // Prefer whichever candidate hooks the keyboard earliest: if an app both
        // registers a global hotkey and has a menu item on the same combo, the
        // global one is what made it appear.
        bindings
            .filter { matches($0, app) }
            .min { HotkeyLayer.classify($0) < HotkeyLayer.classify($1) }
    }

    private static func uniqueNames(_ bindings: [HotkeyBinding]) -> [String] {
        var seen: Set<String> = []
        return bindings.map(\.ownerName).filter { seen.insert($0).inserted }
    }

    @MainActor
    private static func display(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> String {
        ShortcutFormatter.displayString(
            keyCode: UInt32(keyCode),
            carbonModifiers: ShortcutFormatter.carbonModifiers(from: modifiers)
        )
    }

    private static func joined(_ names: [String]) -> String {
        switch names.count {
        case 0: ""
        case 1: names[0]
        case 2: "\(names[0]) 和 \(names[1])"
        default: names.dropLast().joined(separator: "、") + " 和 \(names[names.count - 1])"
        }
    }
}
