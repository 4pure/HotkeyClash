import AppKit

/// Compares the conflicts from one scan against the last, so the app can tell the
/// user what actually changed instead of just re-presenting the whole list.
///
/// Identity is the key combo itself (keyCode + modifiers), never the `Conflict`'s
/// `id`, which is minted fresh on every scan. Two scans that both flag Cmd+Space
/// are the same conflict even though their UUIDs differ. The packing here matches
/// what `ConflictDetector` uses internally to group bindings.
///
/// Pure value-in, value-out. The scanner feeds it real conflicts only (the
/// always-on ones); focus-dependent menu overlaps churn every time an app opens
/// or closes, so counting those as "new" would be noise, not news.
enum ConflictDiff {

    /// Stable cross-scan key for a conflict: keyCode in the low 16 bits, the
    /// normalized modifier rawValue above it.
    static func key(for conflict: Conflict) -> UInt64 {
        UInt64(conflict.keyCode) | (UInt64(conflict.modifiers.rawValue) << 16)
    }

    /// Conflicts present in `current` but absent from `previous`. A nil `previous`
    /// means there is no baseline yet (the first scan of the session), so nothing
    /// counts as newly appeared. Order follows `current`.
    static func newlyAppeared(previous: Set<UInt64>?, current: [Conflict]) -> [Conflict] {
        guard let previous else { return [] }
        return current.filter { !previous.contains(key(for: $0)) }
    }

    /// Title and body for the "new conflicts" notification. Pure so the wording
    /// stays under test without standing up UserNotifications. Expects a non-empty
    /// list (the caller only posts when something appeared).
    static func notificationText(newConflicts: [Conflict]) -> (title: String, body: String) {
        let combos = newConflicts.map(\.displayString)

        if newConflicts.count == 1 {
            let apps = ownerList(newConflicts[0])
            return (
                title: "发现新的快捷键冲突",
                body: "\(combos[0]) 现被 \(apps) 占用。"
            )
        }

        let title = "发现 \(newConflicts.count) 个新的快捷键冲突"
        // Name the first couple of combos and roll the rest into a count, so the
        // banner stays short no matter how many appeared at once.
        let body: String
        switch combos.count {
        case 2:
            body = "\(combos[0]) 和 \(combos[1]) 发生冲突。"
        case 3:
            body = "\(combos[0])、\(combos[1]) 和 \(combos[2]) 发生冲突。"
        default:
            let shown = combos.prefix(2).joined(separator: "、")
            body = "\(shown) 以及另外 \(combos.count - 2) 个发生冲突。"
        }
        return (title: title, body: body)
    }

    /// The distinct app names in a conflict, joined for prose ("A and B", "A, B
    /// and C"). Keyed by bundle id where present so the same app listed twice
    /// collapses to one name.
    private static func ownerList(_ conflict: Conflict) -> String {
        var seen: Set<String> = []
        var names: [String] = []
        for binding in conflict.bindings {
            let key = binding.ownerBundleID ?? binding.ownerName
            if seen.insert(key).inserted {
                names.append(binding.ownerName)
            }
        }

        switch names.count {
        case 0: return "其他应用"
        case 1: return names[0]
        case 2: return "\(names[0]) 和 \(names[1])"
        default:
            let head = names.dropLast().joined(separator: "、")
            return "\(head) 和 \(names[names.count - 1])"
        }
    }
}
