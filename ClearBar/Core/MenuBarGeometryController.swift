// [INPUT]: AppKit 状态项、显示器、排序文件、悬停检查与可释放的菜单栏显示规则。
// [OUTPUT]: 单击隐藏或恢复、右键弹窗、屏幕切换与退出时的恢复。
// [POS]: 只创建控制图标和一个可拖动的分隔符，按系统能力选择隐藏方式。

import AppKit
import Carbon
import SwiftUI

enum MenuBarArrangementStatus: Equatable, Sendable {
    case unknown
    case valid
    case invalid
}

@MainActor
final class MenuBarGeometryController: NSObject {
    private typealias Layout = AdaptiveSeparatorLayout
    static let modern = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
    private let controlItem: NSStatusItem
    private let separatorItem: NSStatusItem
    private let popover = NSPopover()
    private weak var store: ClearBarStore?
    private var screenParametersObserver: NSObjectProtocol?
    private var displays = DisplayGeometry.current
    private let orderAccess = MenuBarOrderAccess()
    private var restriction: CBMenuBarVisibility?
    private var postHideCheck: Task<Void, Never>?
    private var activeLayout: Layout?

    private struct DisplayGeometry: Equatable {
        let number: UInt32?
        let frame: CGRect
        let scale: CGFloat
        let auxiliaryArea: CGRect?

        @MainActor static var current: [Self] {
            NSScreen.screens.map {
                Self(
                    number: ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value,
                    frame: $0.frame,
                    scale: $0.backingScaleFactor,
                    auxiliaryArea: NSApp.userInterfaceLayoutDirection == .rightToLeft
                        ? $0.auxiliaryTopLeftArea : $0.auxiliaryTopRightArea
                )
            }
        }
    }

    #if DEBUG
    private var debugCommandTimer: Timer?
    private var witnessItem: NSStatusItem?
    #endif

    private var frames: Layout.Frames {
        Layout.Frames(
            control: controlItem.button?.window?.frame ?? .zero,
            separator: separatorItem.button?.window?.frame ?? .zero,
            rightToLeft: NSApp.userInterfaceLayoutDirection == .rightToLeft
        )
    }

    var arrangementStatus: MenuBarArrangementStatus {
        if activeLayout != nil { return .valid }
        let current = frames
        guard current.ready else { return .unknown }
        if Self.modern && current.stacked { return .valid } // hideByApplication checks the saved order
        return current.ordered ? .valid : .invalid
    }

    init(store: ClearBarStore) {
        self.store = store
        self.controlItem = Self.statusItem(
            Self.modern ? Layout.controlName : "ClearBar.Control", length: NSStatusItem.squareLength
        )
        self.separatorItem = Self.statusItem(
            Self.modern ? Layout.dividerName : "ClearBar.Separator", length: Layout.dividerWidth
        )

        super.init()

        configureControlItem()
        configureSeparatorItem()
        configurePopover(store: store)
        observeScreenChanges()

        #if DEBUG
        installDebugHooks()
        #endif
    }

    private static func statusItem(_ name: String, length: CGFloat) -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: length)
        item.autosaveName = name
        item.isVisible = true
        item.behavior = []
        return item
    }

    private var proposedLayout: Layout {
        Layout.choose(
            modern: Self.modern, screens: displays.map(\.frame),
            trailingArea: displays.first?.auxiliaryArea, frames: frames
        )
    }

    func revealIcons() {
        postHideCheck?.cancel()
        postHideCheck = nil
        orderAccess.cancel()
        restriction?.invalidate()
        restriction = nil
        activeLayout = nil
        separatorItem.length = Layout.dividerWidth
        separatorItem.button?.action = #selector(controlItemClicked)
        separatorItem.button?.image = Self.makeSeparatorImage()
        updateControlImage(collapsed: false)
    }

    func hideIcons(allowPrompt: Bool, click: CGPoint?) async throws {
        try Task.checkCancellation()
        let layout = proposedLayout
        switch layout {
        case .native:
            try await hideByApplication(allowPrompt: allowPrompt, click: click)
        case .overflow(let length), .legacy(let length):
            if case .overflow = layout {
                var hover = MenuBarHoverGuard()
                try await waitForHoverEnd(&hover, hiding: nil, click: click)
                guard proposedLayout == layout else { throw ClearBarError.arrangementNotReady }
            }
            separatorItem.button?.action = nil
            separatorItem.button?.image = nil
            separatorItem.length = length
            guard separatorItem.length == length else { throw ClearBarError.geometryDidNotChange }
        }
        try Task.checkCancellation()
        activeLayout = layout
        updateControlImage(collapsed: true)
    }

    @discardableResult
    private func waitForHoverEnd(
        _ hover: inout MenuBarHoverGuard, hiding: Set<pid_t>?, click: CGPoint?
    ) async throws -> Bool {
        var waited = false
        while true {
            try Task.checkCancellation()
            let risk = MenuBarHoverGuard.currentRisk(hiding: hiding, frames: frames, click: click)
            switch hover.decision(at: ProcessInfo.processInfo.systemUptime, busy: risk != nil) {
            case .ready: return waited
            case .leaveExpanded: throw ClearBarError.hoverActive(risk?.applicationName)
            case .wait:
                if !waited { showHourglass() }
                waited = true
                try await Task.sleep(for: .milliseconds(125))
            }
        }
    }

    private func hideByApplication(allowPrompt: Bool, click: CGPoint?) async throws {
        guard CBMenuBarVisibility.isSupported() else { throw ClearBarError.nativeUnavailable }
        // macOS may conceal even an allowed item's owner outside /Applications.
        // Never start a restriction that can take away the restore control.
        guard Bundle.main.bundleURL.resolvingSymlinksInPath().path.hasPrefix("/Applications/"),
              let owner = Bundle.main.bundleIdentifier else { throw ClearBarError.installRequired }

        var hover = MenuBarHoverGuard()
        var selection = try await readSelection(owner: owner, allowPrompt: allowPrompt)
        var keep: Set<String>
        var hiding: Set<pid_t>
        while true {
            let apps = NSWorkspace.shared.runningApplications
            hiding = Set(apps.compactMap { app -> pid_t? in
                guard let id = app.bundleIdentifier, selection.hidden.contains(id) else { return nil }
                return app.processIdentifier
            })
            guard !hiding.isEmpty else { throw ClearBarError.noIconsOnLeft }
            if try await waitForHoverEnd(&hover, hiding: hiding, click: click) {
                // Icons can be dragged and processes can restart while waiting.
                selection = try await readSelection(owner: owner, allowPrompt: false)
                continue
            }
            let running = Set(apps.compactMap(\.bundleIdentifier))
            keep = running.subtracting(selection.hidden).union(selection.visible)
            break
        }
        try Task.checkCancellation()
        let token = CBMenuBarVisibility()
        restriction = token
        let success = await withCheckedContinuation { continuation in
            token.activate(keeping: keep.sorted()) { continuation.resume(returning: $0) }
        }
        try Task.checkCancellation()
        guard success, restriction === token else { throw ClearBarError.nativeUnavailable }
        checkAfterHiding(owner: owner, selection: selection, hiding: hiding)
    }

    private func showHourglass() {
        controlItem.button?.image = NSImage(
            systemSymbolName: "hourglass", accessibilityDescription: L10n.string("Adjusting layout")
        )
    }

    private func readSelection(owner: String, allowPrompt: Bool) async throws -> Layout.Order.Selection {
        // A newly created divider can appear on screen seconds before its
        // autosave name reaches disk. A second click cancels the wait.
        for attempt in 0...20 {
            let order = try await orderAccess.read(allowPrompt: allowPrompt && attempt == 0)
            try Task.checkCancellation()
            if let selection = order.selection(for: owner) { return selection }
            guard attempt < 20 else { break }
            if attempt == 0 { showHourglass() }
            try await Task.sleep(for: .seconds(1))
        }
        throw ClearBarError.orderNotReady
    }

    // A tip may already be scheduled when the restriction takes effect. If
    // the same window persists, restore access to its icon for a real exit.
    private func checkAfterHiding(owner: String, selection: Layout.Order.Selection, hiding: Set<pid_t>) {
        postHideCheck = Task { @MainActor [weak self] in
            var previous: MenuBarHoverGuard.Risk?
            for seconds in [1, 1, 1, 3, 4, 5, 6] {
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled, let self, self.activeLayout == .native else { return }
                if seconds == 1 {
                    let risk = MenuBarHoverGuard.currentRisk(hiding: hiding)
                    if let risk, risk == previous {
                        self.store?.exitCleanMode()
                        self.store?.errorMessage = ClearBarError.hoverActive(risk.applicationName).localizedDescription
                        return
                    }
                    previous = risk
                }
                // A Command-drag just before clicking can reach the order file late.
                let order = try? await self.orderAccess.read(allowPrompt: false)
                guard !Task.isCancelled else { return }
                guard let updated = order?.selection(for: owner) else {
                    self.store?.exitCleanMode()
                    return
                }
                if updated.hidden != selection.hidden {
                    self.store?.layoutChanged()
                    return
                }
            }
        }
    }

    private func updateControlImage(collapsed: Bool) {
        let image = collapsed
            ? NSImage(systemSymbolName: "chevron.left", accessibilityDescription: L10n.string("Show"))
            : NSImage(named: "MenuBarIcon")
        image?.isTemplate = true
        image?.size = NSSize(width: 16, height: 16)
        controlItem.button?.image = image
    }

    func showPopover() {
        guard let button = controlItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func closePopover() {
        guard popover.isShown else { return }
        popover.close()
    }

    func prepareForTermination() {
        closePopover()
        revealIcons()
    }

    private func configureControlItem() {
        guard let button = controlItem.button else { return }
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(controlItemClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func configureSeparatorItem() {
        guard let button = separatorItem.button else { return }
        button.imagePosition = .imageOnly
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        revealIcons()
    }

    private func configurePopover(store: ClearBarStore) {
        let hostingController = NSHostingController(rootView: PopoverRootView(store: store))
        hostingController.sizingOptions = [.preferredContentSize]

        popover.contentViewController = hostingController
        popover.behavior = .transient
        popover.animates = true
    }

    private func observeScreenChanges() {
        screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.displayConfigurationChanged()
            }
        }
    }

    private func displayConfigurationChanged() {
        let updated = DisplayGeometry.current
        guard displays != updated else { return }
        displays = updated
        // A temporary per-app restriction is independent of the active screen.
        if activeLayout != .native { store?.layoutChanged() }
    }

    @objc private func controlItemClicked() {
        let openPanel = NSApp.currentEvent?.type == .rightMouseUp || NSEvent.modifierFlags.contains(.option)
        handleControlClick(isRightClick: openPanel, click: NSEvent.mouseLocation)
    }

    private func handleControlClick(isRightClick: Bool, click: CGPoint? = nil) {
        guard let store else { return }
        store.refreshArrangementStatus()

        if isRightClick {
            if popover.isShown {
                closePopover()
            } else {
                showPopover()
            }
            return
        }

        store.toggleCleanMode(click: click)
    }

    private static func makeSeparatorImage() -> NSImage {
        let size = NSSize(width: Layout.dividerWidth, height: 18)
        let image = NSImage(size: size)
        image.lockFocus()

        let path = NSBezierPath()
        path.lineWidth = 1.4
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: size.width / 2, y: 4))
        path.line(to: NSPoint(x: size.width / 2, y: 14))
        NSColor.black.withAlphaComponent(0.68).setStroke()
        path.stroke()

        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    deinit {
        postHideCheck?.cancel()
        if let screenParametersObserver {
            NotificationCenter.default.removeObserver(screenParametersObserver)
        }
        #if DEBUG
        debugCommandTimer?.invalidate()
        #endif
    }
}

#if DEBUG
extension MenuBarGeometryController {
    private var debugCommandURL: URL {
        URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("tmp/clearbar-debug-command", isDirectory: false)
    }

    private var debugStateURL: URL {
        URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("tmp/clearbar-debug-state.json", isDirectory: false)
    }

    func installDebugHooks() {
        if CommandLine.arguments.contains("--layout-witness") {
            witnessItem = Self.statusItem("ClearBar.Adaptive.Witness", length: NSStatusItem.squareLength)
            witnessItem?.button?.title = "W"
        }
        try? FileManager.default.createDirectory(
            at: debugCommandURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        debugCommandTimer?.invalidate()
        debugCommandTimer = Timer.scheduledTimer(
            timeInterval: 0.25,
            target: self,
            selector: #selector(processDebugCommandFile(_:)),
            userInfo: nil,
            repeats: true
        )
    }

    @objc private func processDebugCommandFile(_ timer: Timer) {
        guard let data = try? Data(contentsOf: debugCommandURL),
              let command = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !command.isEmpty
        else { return }

        try? FileManager.default.removeItem(at: debugCommandURL)

        switch command {
        case "hide":
            store?.enterCleanMode()
        case "show":
            store?.exitCleanMode()
        case "toggle":
            store?.toggleCleanMode()
        case "peek":
            store?.quickPeek()
        case "shortcut-test":
            _ = store?.updateKeyboardShortcut(KeyboardShortcut(
                keyCode: UInt32(kVK_ANSI_J),
                carbonModifiers: UInt32(controlKey | optionKey)
            ))
        case "shortcut-default":
            _ = store?.resetKeyboardShortcut()
        case "click-left":
            handleControlClick(isRightClick: false)
        case "click-right":
            handleControlClick(isRightClick: true)
        case "add-witness":
            if witnessItem == nil {
                witnessItem = Self.statusItem("ClearBar.Adaptive.Witness", length: NSStatusItem.squareLength)
                witnessItem?.button?.title = "W"
            }
        case "display-change":
            store?.layoutChanged()
        case "quit":
            NSApp.terminate(nil)
        case "dump-state":
            writeDebugState()
        default:
            break
        }
    }

    private func writeDebugState() {
        let screenWidths = NSScreen.screens.map(\.frame.width)
        let separatorFrame = separatorItem.button?.window?.frame ?? .zero
        let controlFrame = controlItem.button?.window?.frame ?? .zero
        let payload: [String: Any] = [
            "isHidden": store?.isCleanMode == true && store?.isQuickPeekActive == false,
            "adjusting": store?.isAdjustingLayout ?? false,
            "peek": store?.isQuickPeekActive ?? false,
            "error": store?.errorMessage ?? "",
            "separatorLength": separatorItem.length,
            "witnessFrame": NSStringFromRect(witnessItem?.button?.window?.frame ?? .zero),
            "layout": String(describing: activeLayout ?? proposedLayout),
            "hasRestriction": restriction != nil,
            "pickerReady": orderAccess.pickerReady,
            "arrangementStatus": String(describing: arrangementStatus),
            "separatorFrame": NSStringFromRect(separatorFrame),
            "controlFrame": NSStringFromRect(controlFrame),
            "screenWidths": screenWidths.map(Double.init),
            "shortcut": store?.keyboardShortcut.displayString ?? "",
            "shortcutError": store?.shortcutErrorMessage ?? "",
            "popoverShown": popover.isShown,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? data.write(to: debugStateURL, options: .atomic)
    }
}
#endif
