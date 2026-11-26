import SwiftUI

/// The live test, sitting directly under the static guess it exists to check.
///
/// Placement is the argument: the guess says who it thinks wins, and immediately
/// below it is the button that finds out for real. When the two disagree, the
/// disagreement is said out loud rather than left for the user to spot.
struct ShortcutTestCallout: View {
    let conflict: Conflict
    var tester: ShortcutTester

    /// The tester is shared across the whole panel, so anything it is holding
    /// belongs to whichever conflict started it, not necessarily this one.
    private var state: ShortcutTester.State {
        tester.conflictID == conflict.id ? tester.state : .idle
    }

    var body: some View {
        Group {
            switch state {
            case .idle:
                prompt
            case let .unavailable(reason):
                unavailable(reason)
            case let .listening(secondsRemaining):
                listening(secondsRemaining: secondsRemaining)
            case .finished:
                // Always present for a finished test of this conflict; the tester
                // builds it so the binding list below can mark the same winner.
                if let verdict = tester.verdict(for: conflict) {
                    finished(verdict: verdict)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - States

    private var prompt: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "wave.3.right")
                .scaledFont(.callout)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("不确定？观察真实按键")
                    .scaledFont(.callout, weight: .semibold)
                Text("HotkeyClash 会暂时让开，你按下 \(conflict.displayString)，它会报告按键发生了什么。")
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button("测试") { tester.start(for: conflict) }
                .controlSize(.small)
        }
    }

    private func unavailable(_ reason: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .scaledFont(.callout)
                .foregroundStyle(.orange)
                .padding(.top, 1)

            Text(reason)
                .scaledFont(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Button("再试一次") { tester.start(for: conflict) }
                .controlSize(.small)
        }
    }

    private func listening(secondsRemaining: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            ProgressView()
                .controlSize(.small)

            VStack(alignment: .leading, spacing: 2) {
                Text("正在监听。请立即按下 \(conflict.displayString)。")
                    .scaledFont(.callout, weight: .semibold)
                Text("焦点已回到你之前所在的应用。若要在其他应用中测试，请先点进去。剩余 \(secondsRemaining) 秒。")
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button("取消") { tester.cancel() }
                .controlSize(.small)
        }
    }

    private func finished(verdict: ShortcutTestVerdict) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: verdict.iconName)
                .scaledFont(.callout)
                .foregroundStyle(tint(for: verdict.tone))
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(verdict.headline)
                    .scaledFont(.callout, weight: .semibold)
                    .foregroundStyle(tint(for: verdict.tone))

                Text(verdict.summary)
                    .scaledFont(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let note = disagreementNote(for: verdict) {
                    Text(note)
                        .scaledFont(.callout)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            Button("再测一次") { tester.start(for: conflict) }
                .controlSize(.small)
        }
    }

    // MARK: - Verdict

    /// Calls out the case worth knowing about: the live test found a different
    /// winner than the layer heuristic predicted. That is the heuristic being
    /// wrong, and burying it would defeat the point of testing at all.
    private func disagreementNote(for verdict: ShortcutTestVerdict) -> String? {
        guard case let .likely(predicted, _) = conflict.likelyWinner else { return nil }
        switch verdict {
        case let .reachedApp(binding, _) where binding.id != predicted.id:
            return "上方推测指向 \(predicted.ownerName)。这才是实际结果。"
        case let .swallowedByTap(candidates)
            where candidates.count == 1 && candidates[0] != predicted.ownerName:
            return "上方推测指向 \(predicted.ownerName)。这才是实际结果。"
        case .unregisteredApp:
            return "上方推测指向扫描已知的 \(predicted.ownerName)。而此项不在扫描记录中。"
        default:
            return nil
        }
    }

    private func tint(for tone: ShortcutTestVerdict.Tone) -> Color {
        switch tone {
        case .confirmed: .green
        case .informative: .blue
        case .inconclusive: .secondary
        }
    }
}
