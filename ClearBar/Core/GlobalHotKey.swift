// [INPUT]: 依赖 Carbon HIToolbox 的 RegisterEventHotKey/InstallEventHandler
// [OUTPUT]: 提供 GlobalHotKeyManager 的全局快捷键注册与注销能力
// [POS]: Core 层唯一的热键边界，不理解 Clean Mode，只向上转发触发回调
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import Carbon
import Foundation

@MainActor
final class GlobalHotKeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var onTrigger: (() -> Void)?

    private static weak var sharedInstance: GlobalHotKeyManager?

    /// 注册全局快捷键（默认 Control + Option + H），无需辅助功能或输入监控权限
    @discardableResult
    func register(
        keyCode: UInt32 = UInt32(kVK_ANSI_H),
        modifiers: UInt32 = UInt32(controlKey | optionKey),
        onTrigger: @escaping () -> Void
    ) -> Bool {
        unregister()
        self.onTrigger = onTrigger
        Self.sharedInstance = self

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, _, _ in
            Task { @MainActor in
                GlobalHotKeyManager.sharedInstance?.onTrigger?()
            }
            return noErr
        }

        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
        guard handlerStatus == noErr else {
            unregister()
            return false
        }

        let hotKeyID = EventHotKeyID(signature: OSType(0x434C4252), id: 1) // 'CLBR'
        let hotKeyStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard hotKeyStatus == noErr, hotKeyRef != nil else {
            unregister()
            return false
        }
        return true
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        onTrigger = nil
    }
}
