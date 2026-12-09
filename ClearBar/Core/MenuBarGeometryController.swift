// [INPUT]: 依赖 AppKit 的 NSStatusItem/NSPopover/NSScreen 与 SwiftUI 的 NSHostingController
// [OUTPUT]: 提供 MenuBarGeometryController 与 MenuBarArrangementStatus
// [POS]: Core 层唯一的菜单栏几何边界，封装分隔符伸缩、弹窗承载与多显示器重算
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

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
    static let visibleSeparatorLength: CGFloat = 18
    private static let maximumSeparatorLength: CGFloat = 10_000
    private static let minimumHiddenSeparatorLength: CGFloat = 500

    private let controlItem: NSStatusItem
    private let separatorItem: NSStatusItem
    private let popover: NSPopover
    private weak var store: ClearBarStore?
    private var screenParametersObserver: NSObjectProtocol?
    #if DEBUG
    private var debugCommandTimer: Timer?
    #endif

    var isHidden: Bool {
        separatorItem.length > Self.visibleSeparatorLength + 1
    }

    var arrangementStatus: MenuBarArrangementStatus {
        guard let separatorOrigin = separatorItem.button?.window?.frame.origin,
              let controlOrigin = controlItem.button?.window?.frame.origin,
              separatorOrigin != .zero,
              controlOrigin != .zero
        else { return .unknown }

        let isLTR = NSApplication.shared.userInterfaceLayoutDirection == .leftToRight
        let separatorIsOnHiddenSide = isLTR
            ? controlOrigin.x >= separatorOrigin.x
            : controlOrigin.x <= separatorOrigin.x
        return separatorIsOnHiddenSide ? .valid : .invalid
    }

    init(store: ClearBarStore) {
        self.store = store
        self.controlItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.separatorItem = NSStatusBar.system.statusItem(withLength: Self.visibleSeparatorLength)
        self.popover = NSPopover()

        super.init()

        configureControlItem()
        configureSeparatorItem()
        configurePopover(store: store)
        observeScreenChanges()

        #if DEBUG
        installDebugHooks()
        #endif
    }

    static func hiddenSeparatorLength(screenWidths: [CGFloat]) -> CGFloat {
        let widestScreen = screenWidths.max() ?? 1728
        return max(minimumHiddenSeparatorLength, min(widestScreen * 2, maximumSeparatorLength))
    }

    func setIconsHidden(_ hidden: Bool) {
        separatorItem.length = hidden
            ? Self.hiddenSeparatorLength(screenWidths: NSScreen.screens.map(\.frame.width))
            : Self.visibleSeparatorLength
        separatorItem.button?.image = hidden ? nil : Self.makeSeparatorImage()
        separatorItem.button?.toolTip = hidden
            ? nil
            : L10n.string("Command-drag this separator to choose which icons ClearBar hides")
    }

    func invalidateLayout() {
        guard isHidden else { return }
        separatorItem.length = Self.hiddenSeparatorLength(screenWidths: NSScreen.screens.map(\.frame.width))
    }

    func showPopover() {
        guard let button = controlItem.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func closePopover() {
        guard popover.isShown else { return }
        popover.close()
    }

    func prepareForTermination() {
        closePopover()
        setIconsHidden(false)
    }

    private func configureControlItem() {
        controlItem.autosaveName = "ClearBar.Control"
        controlItem.isVisible = true
        controlItem.behavior = []

        guard let button = controlItem.button else { return }
        let image = NSImage(named: "MenuBarIcon")
        image?.isTemplate = true
        image?.size = NSSize(width: 16, height: 16)
        button.image = image
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(controlItemClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = L10n.string("Left-click to hide or show. Right-click for ClearBar settings.")
    }

    private func configureSeparatorItem() {
        separatorItem.autosaveName = "ClearBar.Separator"
        separatorItem.isVisible = true
        separatorItem.behavior = []

        guard let button = separatorItem.button else { return }
        button.image = Self.makeSeparatorImage()
        button.imagePosition = .imageOnly
        button.toolTip = L10n.string("Command-drag this separator to choose which icons ClearBar hides")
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
                self?.invalidateLayout()
            }
        }
    }

    @objc private func controlItemClicked() {
        handleControlClick(isRightClick: NSApp.currentEvent?.type == .rightMouseUp)
    }

    private func handleControlClick(isRightClick: Bool) {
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

        if store.isQuickPeekActive {
            store.enterCleanMode()
        } else {
            store.toggleCleanMode()
        }
    }

    private static func makeSeparatorImage() -> NSImage {
        let size = NSSize(width: 10, height: 18)
        let image = NSImage(size: size)
        image.lockFocus()

        let path = NSBezierPath()
        path.lineWidth = 1.4
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: 5, y: 4))
        path.line(to: NSPoint(x: 5, y: 14))
        NSColor.black.withAlphaComponent(0.68).setStroke()
        path.stroke()

        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    deinit {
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
            "isHidden": isHidden,
            "separatorLength": separatorItem.length,
            "expectedHiddenLength": Self.hiddenSeparatorLength(screenWidths: screenWidths),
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
