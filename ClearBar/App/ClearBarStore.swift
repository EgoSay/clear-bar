// [INPUT]: 依赖 MenuBarGeometryController 的菜单栏隐藏与恢复能力、ServiceManagement 的登录项状态、AppKit 的屏幕与外观服务
// [OUTPUT]: 提供 ClearBarStore 与 ClearBarError，承载可取消的悬停等待与布局调整、Clean Mode、Quick Peek 与用户偏好
// [POS]: App 层统一点击、热键、定时恢复、显示器变化与 App Intents 的隐藏请求
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import AppKit
import Foundation
import Observation
import ServiceManagement

enum ClearBarError: LocalizedError, Sendable {
    case controllerUnavailable
    case arrangementInvalid
    case arrangementNotReady
    case geometryDidNotChange
    case installRequired
    case orderUnavailable
    case orderNotReady
    case noIconsOnLeft
    case nativeUnavailable
    case hoverActive(String?)

    var errorDescription: String? {
        switch self {
        case .controllerUnavailable:
            return L10n.string("ClearBar is still starting. Try again in a moment.")
        case .arrangementInvalid:
            return L10n.string("The separator is not positioned correctly. Command-drag it so the ClearBar icon stays on its right, then try again.")
        case .arrangementNotReady:
            return L10n.string("macOS has not finished placing the menu bar items yet. Try again in a moment.")
        case .geometryDidNotChange:
            return L10n.string("macOS did not apply the menu bar layout change.")
        case .installRequired:
            return L10n.string("Move ClearBar to /Applications and reopen it there so the restore button stays visible.")
        case .orderUnavailable:
            return L10n.string("Click Hide and select the menu bar order file com.apple.MenuBar.plist.")
        case .orderNotReady:
            return L10n.string("macOS has not saved the divider position. Command-drag the divider to the left of ClearBar, then try again.")
        case .noIconsOnLeft:
            return L10n.string("Command-drag an app icon to the left of the divider. Keep all icons from the same app together.")
        case .nativeUnavailable:
            return L10n.string("macOS could not hide the icons. ClearBar left the menu bar expanded.")
        case .hoverActive(let application):
            if let application {
                return L10n.string("A tooltip from \(application) may still be visible. Hover over its menu bar icon briefly, then move away.")
            }
            return L10n.string("Move off the menu bar and try again. If a tooltip is stuck, hover over its icon briefly, then move away.")
        }
    }
}

@Observable
@MainActor
final class ClearBarStore {
    static let shared = ClearBarStore()

    private(set) var isCleanMode = false
    private(set) var isQuickPeekActive = false
    var isAdjustingLayout: Bool { hideTask != nil }
    private var shouldReveal: Bool { isAdjustingLayout || (isCleanMode && !isQuickPeekActive) }
    private(set) var hasOrderAccess = MenuBarOrderAccess.hasBookmark
    var quickPeekDeadline: Date?
    var arrangementStatus: MenuBarArrangementStatus = .unknown
    var errorMessage: String?
    var shortcutErrorMessage: String?
    private(set) var keyboardShortcut: KeyboardShortcut

    var autoRehide: AutoRehideOption {
        didSet {
            UserDefaults.standard.set(autoRehide.rawValue, forKey: "autoRehideSeconds")
        }
    }

    var themeMode: AppThemeMode {
        didSet {
            UserDefaults.standard.set(themeMode.rawValue, forKey: "appThemeMode")
            applyAppearance()
        }
    }

    var languageMode: AppLanguageMode {
        didSet {
            UserDefaults.standard.set(languageMode.rawValue, forKey: AppLanguageMode.storageKey)
            applyLanguagePreference()
        }
    }

    var launchAtLoginEnabled: Bool
    var updateState: UpdateState = .idle

    private weak var geometryController: MenuBarGeometryController?
    var shortcutRegistrationHandler: ((KeyboardShortcut) -> Bool)?
    var shortcutRecordingStateHandler: ((Bool) -> Void)?
    private var rehideTask: Task<Void, Never>?
    private var hideTask: Task<Void, Error>?
    private var isReady = false

    init() {
        let savedSeconds = UserDefaults.standard.object(forKey: "autoRehideSeconds") as? Int
        self.autoRehide = savedSeconds.flatMap(AutoRehideOption.init(rawValue:)) ?? .seconds30
        let savedTheme = UserDefaults.standard.string(forKey: "appThemeMode")
        self.themeMode = savedTheme.flatMap(AppThemeMode.init(rawValue:)) ?? .auto
        let savedLanguage = UserDefaults.standard.string(forKey: AppLanguageMode.storageKey)
        self.languageMode = savedLanguage.flatMap(AppLanguageMode.init(rawValue:)) ?? .system
        let savedShortcut = UserDefaults.standard.data(forKey: KeyboardShortcut.storageKey)
        self.keyboardShortcut = savedShortcut
            .flatMap { try? JSONDecoder().decode(KeyboardShortcut.self, from: $0) } ?? .default
        self.launchAtLoginEnabled = SMAppService.mainApp.status == .enabled

        applyAppearance()
        applyLanguagePreference()
    }

    func attachGeometryController(_ controller: MenuBarGeometryController) {
        geometryController = controller
        isReady = true
        refreshArrangementStatus()
    }

    func waitUntilReady() async throws {
        for _ in 0..<100 {
            if isReady { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw ClearBarError.controllerUnavailable
    }

    // MARK: - Clean Mode

    func toggleCleanMode(click: CGPoint? = nil) {
        if shouldReveal {
            exitCleanMode()
        } else {
            enterCleanMode(click: click)
        }
    }

    func toggleCleanModeAsync() async throws {
        if shouldReveal {
            exitCleanMode()
        } else {
            try await startHiding(allowPrompt: false).value
        }
    }

    func enterCleanMode(allowPrompt: Bool = true, click: CGPoint? = nil) {
        guard !isAdjustingLayout, !isCleanMode || isQuickPeekActive else { return }
        _ = startHiding(allowPrompt: allowPrompt, click: click)
    }

    private func startHiding(allowPrompt: Bool, click: CGPoint? = nil) -> Task<Void, Error> {
        errorMessage = nil
        cancelQuickPeek()
        isCleanMode = false
        geometryController?.closePopover()
        let task = Task { @MainActor in
            // A second click may already own the layout when a cancelled request resumes.
            defer {
                if !Task.isCancelled { hideTask = nil }
                hasOrderAccess = MenuBarOrderAccess.hasBookmark
            }
            do {
                try Task.checkCancellation()
                guard let controller = geometryController else { throw ClearBarError.controllerUnavailable }
                try await waitForValidArrangement()
                try await controller.hideIcons(allowPrompt: allowPrompt, click: click)
                try Task.checkCancellation()
                isCleanMode = true
                refreshArrangementStatus()
            } catch {
                guard !Task.isCancelled else { throw CancellationError() }
                geometryController?.revealIcons()
                if error is CancellationError { throw error }
                errorMessage = error.localizedDescription
                if case ClearBarError.hoverActive = error { throw error }
                if allowPrompt { geometryController?.showPopover() }
                throw error
            }
        }
        hideTask = task
        return task
    }

    func exitCleanMode() {
        hideTask?.cancel()
        hideTask = nil
        errorMessage = nil
        cancelQuickPeek()
        geometryController?.revealIcons()
        isCleanMode = false
        refreshArrangementStatus()
    }

    func forgetOrderAccess() {
        exitCleanMode()
        MenuBarOrderAccess.forget()
        hasOrderAccess = false
    }

    func layoutChanged() {
        guard shouldReveal else { return }
        exitCleanMode()
        enterCleanMode(allowPrompt: false)
    }

    // MARK: - Quick Peek

    func quickPeek(duration: AutoRehideOption? = nil) {
        guard let controller = geometryController else {
            errorMessage = ClearBarError.controllerUnavailable.localizedDescription
            return
        }
        guard isCleanMode else { return }

        errorMessage = nil
        rehideTask?.cancel()
        controller.closePopover()
        controller.revealIcons()
        isQuickPeekActive = true
        scheduleAutoRehide(option: duration ?? autoRehide)
    }

    func remainingSeconds(at now: Date) -> Int? {
        guard let quickPeekDeadline else { return nil }
        let remaining = Int(ceil(quickPeekDeadline.timeIntervalSince(now)))
        return remaining > 0 ? remaining : nil
    }

    // MARK: - Clean Mode Shortcut

    @discardableResult
    func updateKeyboardShortcut(_ shortcut: KeyboardShortcut) -> Bool {
        guard shortcut != keyboardShortcut else {
            let didRegisterCurrent = shortcutRegistrationHandler?(shortcut) ?? true
            shortcutErrorMessage = didRegisterCurrent
                ? nil
                : L10n.string("Could not register this shortcut. Another app or macOS may already use it.")
            return didRegisterCurrent
        }

        let previousShortcut = keyboardShortcut
        keyboardShortcut = shortcut

        let didRegister = shortcutRegistrationHandler?(shortcut) ?? true
        guard didRegister else {
            keyboardShortcut = previousShortcut
            _ = shortcutRegistrationHandler?(previousShortcut)
            shortcutErrorMessage = L10n.string("Could not register this shortcut. Another app or macOS may already use it.")
            return false
        }

        if let data = try? JSONEncoder().encode(shortcut) {
            UserDefaults.standard.set(data, forKey: KeyboardShortcut.storageKey)
        }
        shortcutErrorMessage = nil
        return true
    }

    @discardableResult
    func resetKeyboardShortcut() -> Bool {
        updateKeyboardShortcut(.default)
    }

    func setShortcutRecordingActive(_ active: Bool) {
        shortcutRecordingStateHandler?(active)
    }

    // MARK: - Arrangement & Safety

    func refreshArrangementStatus() {
        arrangementStatus = geometryController?.arrangementStatus ?? .unknown
    }

    func revealAfterReopen() {
        exitCleanMode()
    }

    func prepareForTermination() {
        hideTask?.cancel()
        hideTask = nil
        cancelQuickPeek()
        geometryController?.prepareForTermination()
        isCleanMode = false
    }

    // MARK: - Preferences

    func applyAppearance() {
        let appearance: NSAppearance? = switch themeMode {
        case .auto: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        NSApp.appearance = appearance
        for window in NSApp.windows {
            window.appearance = appearance
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
    }

    // MARK: - Update Check

    enum UpdateState: Equatable {
        case idle
        case checking
        case upToDate
        case available(UpdateChecker.Release)
        case failed(String)
    }

    func checkForUpdates() {
        guard updateState != .checking else { return }
        updateState = .checking
        let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        Task {
            do {
                switch try await UpdateChecker.check(currentVersion: current) {
                case .upToDate: updateState = .upToDate
                case .available(let release): updateState = .available(release)
                }
            } catch {
                updateState = .failed(error.localizedDescription)
            }
        }
    }

    func openReleasePage(_ release: UpdateChecker.Release) {
        NSWorkspace.shared.open(release.pageURL)
    }

    // MARK: - Private

    private func waitForValidArrangement() async throws {
        for _ in 0..<12 {
            let status = geometryController?.arrangementStatus ?? .unknown
            arrangementStatus = status

            switch status {
            case .valid:
                return
            case .invalid:
                throw ClearBarError.arrangementInvalid
            case .unknown:
                try await Task.sleep(for: .milliseconds(100))
            }
        }
        throw ClearBarError.arrangementNotReady
    }

    private func scheduleAutoRehide(option: AutoRehideOption) {
        rehideTask?.cancel()

        guard option != .manual else {
            quickPeekDeadline = nil
            return
        }

        quickPeekDeadline = Date().addingTimeInterval(TimeInterval(option.rawValue))
        rehideTask = Task { @MainActor [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                guard let deadline = self.quickPeekDeadline else { return }
                let waitMilliseconds = max(50, Int(ceil(deadline.timeIntervalSinceNow * 1000)))
                try? await Task.sleep(for: .milliseconds(waitMilliseconds))
                guard !Task.isCancelled else { return }

                let pointer = NSEvent.mouseLocation
                if MenuBarHoverGuard.menuBars.contains(where: { $0.contains(pointer) }) {
                    self.quickPeekDeadline = Date().addingTimeInterval(2)
                    continue
                }

                self.rehideTask = nil
                self.enterCleanMode(allowPrompt: false)
                return
            }
        }
    }

    private func cancelQuickPeek() {
        rehideTask?.cancel()
        rehideTask = nil
        quickPeekDeadline = nil
        isQuickPeekActive = false
    }

    private func applyLanguagePreference() {
        switch languageMode {
        case .system:
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        case .english, .simplifiedChinese:
            UserDefaults.standard.set([languageMode.rawValue], forKey: "AppleLanguages")
        }
    }
}
