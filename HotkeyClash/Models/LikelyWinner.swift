import Foundation

/// A static best guess at which binding actually receives a key combo.
///
/// This is the cheap answer to the question everyone asks first: "fine, but who
/// actually wins?" It reasons purely from `HotkeyLayer`, which means it is right
/// often and honest when it cannot be. Where the layers tie, we say so rather
/// than picking a name and hoping, because the tiebreaker is registration order
/// and nothing on disk records that.
nonisolated enum LikelyWinner: Equatable {
    /// One binding sits strictly lower in the event stack than every other.
    case likely(HotkeyBinding, layer: HotkeyLayer)
    /// Several bindings share the lowest layer, so registration order decides.
    case tied([HotkeyBinding], layer: HotkeyLayer)
    /// Nothing global is involved: only app menu items, so whichever app is
    /// frontmost wins and there is nothing to resolve.
    case focusDependent

    /// Works out the verdict for a set of bindings on the same combo.
    /// Returns nil only for an empty set, which a real conflict never is.
    static func evaluate(_ bindings: [HotkeyBinding]) -> LikelyWinner? {
        guard !bindings.isEmpty else { return nil }

        let layers = bindings.map { ($0, HotkeyLayer.classify($0)) }
        guard let lowest = layers.map(\.1).min() else { return nil }

        // Menu items are the top of the stack, so if that is the lowest layer
        // present then every binding is a menu item and none of them compete.
        if lowest == .menuItem {
            return .focusDependent
        }

        let contenders = layers.filter { $0.1 == lowest }.map(\.0)
        if contenders.count == 1 {
            return .likely(contenders[0], layer: lowest)
        }
        return .tied(contenders, layer: lowest)
    }

    /// Plain-language verdict, used verbatim in the detail pane and the export.
    var summary: String {
        switch self {
        case let .likely(binding, layer):
            "\(binding.ownerName) 最有可能胜出。\(layer.explanation)"
        case let .tied(bindings, layer):
            "\(joined(bindings.map(\.ownerName))) 都挂在同一层，因此谁先注册谁胜出。HotkeyClash 无法读取该注册顺序。\(layer.explanation)"
        case .focusDependent:
            "哪个应用在前台，哪个就胜出。这些都是菜单快捷键，不会为同一次按键互相竞争。"
        }
    }

    /// The binding to mark in the list, when there is a single clear favourite.
    var winningBindingID: UUID? {
        if case let .likely(binding, _) = self {
            return binding.id
        }
        return nil
    }

    private func joined(_ names: [String]) -> String {
        var seen: Set<String> = []
        let unique = names.filter { seen.insert($0).inserted }
        switch unique.count {
        case 0: return ""
        case 1: return unique[0]
        case 2: return "\(unique[0]) 和 \(unique[1])"
        default: return unique.dropLast().joined(separator: "、") + " 和 \(unique[unique.count - 1])"
        }
    }
}
