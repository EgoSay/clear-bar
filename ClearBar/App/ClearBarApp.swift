// [INPUT]: 依赖 AppKit 的 NSApplication 生命周期、GlobalHotKeyManager 与 MenuBarGeometryController
// [OUTPUT]: 提供 ClearBarApp 入口与 AppDelegate
// [POS]: App 层生命周期边界，只负责装配单例、全局快捷键和退出恢复，不承载产品状态
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import AppKit

@main
enum ClearBarApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)

        withExtendedLifetime(delegate) {
            application.run()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hotKeyManager = GlobalHotKeyManager()
    private var geometryController: MenuBarGeometryController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        ProcessInfo.processInfo.disableAutomaticTermination("ClearBar keeps its menu bar control items alive")

        let store = ClearBarStore.shared
        let controller = MenuBarGeometryController(store: store)
        geometryController = controller
        store.attachGeometryController(controller)

        let didRegisterHotKey = hotKeyManager.register { [weak store] in
            store?.toggleCleanMode()
        }
        if !didRegisterHotKey {
            store.errorMessage = L10n.string("Could not register the global shortcut. Another app may already use Control+Option+H.")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        ClearBarStore.shared.revealAfterReopen()
        geometryController?.showPopover()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        ClearBarStore.shared.prepareForTermination()
    }
}
