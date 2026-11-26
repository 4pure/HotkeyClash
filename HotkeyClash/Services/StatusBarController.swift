import AppKit
import SwiftUI

/// 菜单栏图标：显示冲突徽章，双击打开主窗口，右键打开菜单。
@MainActor
final class StatusBarController {
    private var statusItem: NSStatusItem!
    private let onShowMainWindow: () -> Void

    init(onShowMainWindow: @escaping () -> Void) {
        self.onShowMainWindow = onShowMainWindow
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            let image = NSImage(named: "MenuBarIcon")
            image?.isTemplate = true
            button.image = image
            button.action = #selector(handleClick)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func handleClick(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            showContextMenu(from: sender)
            return
        }
        // 仅双击打开主窗口；单击留给右键菜单或其它操作，避免与双击抢先触发。
        guard event?.clickCount == 2 else { return }
        onShowMainWindow()
    }

    private func showContextMenu(from button: NSStatusBarButton) {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "显示窗口", action: #selector(showWindow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "重新扫描", action: #selector(triggerRescan), keyEquivalent: "r"))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "退出 HotkeyClash",
                action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"
            )
        )

        for item in menu.items where item.action != #selector(NSApplication.terminate(_:)) {
            item.target = self
        }

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func showWindow() {
        onShowMainWindow()
    }

    @objc private func triggerRescan() {
        NotificationCenter.default.post(name: .triggerRescan, object: nil)
    }

    @objc private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func updateBadge(count: Int) {
        guard let button = statusItem.button else { return }

        let icon = NSImage(named: "MenuBarIcon")
        icon?.isTemplate = true

        if count > 0 {
            let badgeSize = NSSize(width: 22, height: 22)
            let compositeImage = NSImage(size: badgeSize, flipped: false) { rect in
                if let icon {
                    icon.draw(in: rect)
                }

                let badgeDiameter: CGFloat = 10
                let badgeRect = NSRect(
                    x: rect.maxX - badgeDiameter,
                    y: rect.maxY - badgeDiameter,
                    width: badgeDiameter,
                    height: badgeDiameter
                )
                NSColor.systemRed.setFill()
                NSBezierPath(ovalIn: badgeRect).fill()

                let text = count > 9 ? "+" : "\(count)"
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 7, weight: .bold),
                    .foregroundColor: NSColor.white,
                ]
                let textSize = (text as NSString).size(withAttributes: attrs)
                let textPoint = NSPoint(
                    x: badgeRect.midX - textSize.width / 2,
                    y: badgeRect.midY - textSize.height / 2
                )
                (text as NSString).draw(at: textPoint, withAttributes: attrs)

                return true
            }
            compositeImage.isTemplate = false
            button.image = compositeImage
        } else {
            button.image = icon
        }
    }
}

extension Notification.Name {
    static let triggerRescan = Notification.Name("triggerRescan")
}
