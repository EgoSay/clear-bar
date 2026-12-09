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

        store.shortcutRegistrationHandler = { [weak self] shortcut in
            self?.registerHotKey(shortcut) ?? false
        }
        store.shortcutRecordingStateHandler = { [weak self] isRecording in
            guard let self else { return }
            if isRecording {
                hotKeyManager.unregister()
            } else if !registerHotKey(store.keyboardShortcut) {
                store.shortcutErrorMessage = L10n.string("Could not register this shortcut. Another app or macOS may already use it.")
            }
        }
        if !registerHotKey(store.keyboardShortcut) {
            store.shortcutErrorMessage = L10n.string("Could not register this shortcut. Another app or macOS may already use it.")
        }

        presentControlPanelOnboardingIfNeeded(controller: controller)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        ClearBarStore.shared.revealAfterReopen()
        geometryController?.showPopover()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func presentControlPanelOnboardingIfNeeded(controller: MenuBarGeometryController) {
        let onboardingKey = "hasShownControlPanelOnboarding"
        guard !UserDefaults.standard.bool(forKey: onboardingKey) else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            controller.showPopover()
            UserDefaults.standard.set(true, forKey: onboardingKey)
        }
    }

    private func registerHotKey(_ shortcut: KeyboardShortcut) -> Bool {
        hotKeyManager.register(
            keyCode: shortcut.keyCode,
            modifiers: shortcut.carbonModifiers
        ) {
            ClearBarStore.shared.toggleCleanMode()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        ClearBarStore.shared.prepareForTermination()
    }
}
