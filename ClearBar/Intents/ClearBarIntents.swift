// [INPUT]: 依赖 AppIntents 与 ClearBarStore 的 Clean Mode / Quick Peek 状态机
// [OUTPUT]: 提供 ToggleCleanModeIntent、PeekHiddenIconsIntent 与 Spotlight App Shortcuts
// [POS]: Intents 层的系统动作入口，不直接触碰菜单栏几何对象
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import AppIntents
import Foundation

enum PeekDurationIntentOption: Int, AppEnum, Sendable {
    case seconds15 = 15
    case seconds30 = 30
    case seconds60 = 60
    case manual = 0

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Auto-Hide Duration"
    static let caseDisplayRepresentations: [PeekDurationIntentOption: DisplayRepresentation] = [
        .seconds15: "Hide after 15s",
        .seconds30: "Hide after 30s",
        .seconds60: "Hide after 60s",
        .manual: "Manual",
    ]
}

struct ToggleCleanModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Clean Mode"
    static let description = IntentDescription("Hide or restore the menu bar icons in the ClearBar hidden zone.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = ClearBarStore.shared
        try await store.waitUntilReady()
        try await store.toggleCleanModeAsync()
        return .result()
    }
}

struct PeekHiddenIconsIntent: AppIntent {
    static let title: LocalizedStringResource = "Peek at Hidden Menu Bar Icons"
    static let description = IntentDescription("Temporarily reveal the ClearBar hidden zone, then hide it again automatically.")
    static let openAppWhenRun = false

    @Parameter(title: "Auto-Hide", default: .seconds30)
    var duration: PeekDurationIntentOption

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = ClearBarStore.shared
        try await store.waitUntilReady()
        guard store.isCleanMode else { return .result() }

        store.quickPeek(duration: duration.option)
        return .result()
    }
}

struct ClearBarAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ToggleCleanModeIntent(),
            phrases: [
                "Toggle clean mode with \(.applicationName)",
                "Hide menu bar icons with \(.applicationName)",
                "Show hidden menu bar icons with \(.applicationName)",
            ],
            shortTitle: "Clean Mode",
            systemImageName: "eye.slash"
        )

        AppShortcut(
            intent: PeekHiddenIconsIntent(),
            phrases: [
                "Peek at hidden menu bar icons with \(.applicationName)",
                "Quick peek with \(.applicationName)",
            ],
            shortTitle: "Quick Peek",
            systemImageName: "eye"
        )
    }
}

private extension PeekDurationIntentOption {
    var option: AutoRehideOption {
        switch self {
        case .seconds15: .seconds15
        case .seconds30: .seconds30
        case .seconds60: .seconds60
        case .manual: .manual
        }
    }
}
