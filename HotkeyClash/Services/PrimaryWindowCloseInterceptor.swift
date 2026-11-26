import AppKit
import SwiftUI

/// 挂在主窗口上：开启「关闭时最小化到托盘」时拦截关闭，改为隐藏；其它消息转发给原 delegate。
@MainActor
final class PrimaryWindowCloseInterceptor: NSObject, NSWindowDelegate {
    private weak var original: NSWindowDelegate?
    private let onHideOnClose: () -> Void

    init(onHideOnClose: @escaping () -> Void) {
        self.onHideOnClose = onHideOnClose
        super.init()
    }

    func install(on window: NSWindow) {
        if window.delegate === self {
            return
        }
        if let existing = window.delegate as? PrimaryWindowCloseInterceptor {
            original = existing.original
        } else {
            original = window.delegate
        }
        window.delegate = self
        window.isReleasedWhenClosed = false
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard SettingsManager.isCloseMinimizesToTrayEnabled() else {
            return original?.windowShouldClose?(sender) ?? true
        }
        onHideOnClose()
        return false
    }

    override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) {
            return true
        }
        return original?.responds(to: aSelector) ?? false
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) {
            return original
        }
        return super.forwardingTarget(for: aSelector)
    }
}

/// 标记主窗口，便于与 SwiftUI Settings 场景窗区分；并挂关闭拦截。
struct PrimaryWindowRegistrar: NSViewRepresentable {
    static let identifier = NSUserInterfaceItemIdentifier("HotkeyClash.primary")

    static func isPrimary(_ window: NSWindow) -> Bool {
        window.identifier == identifier
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            Self.apply(to: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            Self.apply(to: nsView.window)
        }
    }

    private static func apply(to window: NSWindow?) {
        guard let window else { return }
        window.identifier = identifier
        AppDelegate.shared?.registerPrimaryWindow(window)
    }
}
