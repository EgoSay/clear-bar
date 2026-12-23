// [INPUT]: 收起瞬间的指针、菜单栏边界和屏幕上窗口的进程、层级与位置。
// [OUTPUT]: 立即收起、等待悬停结束或保留展开状态。
// [POS]: macOS 27 两种收起策略共用。每次请求独立计时，不常驻监听。

import AppKit

struct MenuBarHoverGuard {
    enum Decision { case ready, wait, leaveExpanded }
    enum Risk: Equatable {
        case pointer
        case tip(pid_t, CGWindowID)

        @MainActor var applicationName: String? {
            guard case .tip(let pid, _) = self else { return nil }
            return NSRunningApplication(processIdentifier: pid)?.localizedName
        }
    }

    private var firstRisk: TimeInterval?
    private var clearSince: TimeInterval?

    mutating func decision(at now: TimeInterval, busy: Bool) -> Decision {
        if busy {
            if firstRisk == nil { firstRisk = now }
            clearSince = nil
        }
        guard let firstRisk else { return .ready }
        if now - firstRisk >= 5 { return .leaveExpanded }
        if busy { return .wait }
        // An exit and the removal of the tooltip window happen on separate turns.
        guard let clearSince else {
            self.clearSince = now
            return .wait
        }
        return now - clearSince >= 0.2 ? .ready : .wait
    }

    @MainActor static var menuBars: [CGRect] {
        NSScreen.screens.map { screen in
            let height = max(24, NSStatusBar.system.thickness, screen.safeAreaInsets.top,
                             screen.frame.maxY - screen.visibleFrame.maxY)
            return CGRect(x: screen.frame.minX, y: screen.frame.maxY - height,
                          width: screen.frame.width, height: height)
        }
    }

    static func pointerAtRisk(
        _ point: CGPoint, bars: [CGRect], frames: AdaptiveSeparatorLayout.Frames, click: CGPoint?
    ) -> Bool {
        guard let bar = bars.first(where: { $0.contains(point) }) else { return false }
        // The system can deliver a real button click on a different display
        // from the one AppKit reports for the status item windows.
        if let click, abs(point.x - click.x) < 3, abs(point.y - click.y) < 3 { return false }
        if frames.control.contains(point) || frames.separator.contains(point) { return false }
        guard frames.ready, frames.ordered, !frames.stacked, bar.intersects(frames.separator) else {
            return true
        }
        return frames.rightToLeft ? point.x > frames.separator.maxX : point.x < frames.separator.minX
    }

    // AppKit's NSToolTipPanel was observed at layer 103 on macOS 27.
    // This is a hint, not an API contract. Never read window titles or pixels.
    static func possibleTip(
        windows: [[String: Any]], hiding: Set<pid_t>?, bars: [CGRect], primaryTop: CGFloat,
        overflow: AdaptiveSeparatorLayout.Frames? = nil
    ) -> Risk? {
        func bounds(_ row: [String: Any]) -> CGRect? {
            guard let dict = row[kCGWindowBounds as String] as? [String: Any] else { return nil }
            return CGRect(dictionaryRepresentation: dict as CFDictionary)
        }
        for row in windows {
            guard row[kCGWindowLayer as String] as? Int == 103,
                  let pid = row[kCGWindowOwnerPID as String] as? pid_t,
                  let number = row[kCGWindowNumber as String] as? CGWindowID,
                  hiding?.contains(pid) != false,
                  (row[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let tip = bounds(row), !tip.isEmpty else { continue }
            // WindowServer coordinates start at the top left of the primary display.
            let top = primaryTop - tip.minY
            if bars.contains(where: {
                $0.minX <= tip.midX && tip.midX < $0.maxX && $0.minY - $0.height <= top && top <= $0.maxY
            }) {
                if let overflow {
                    let right = overflow.rightToLeft
                    if right ? tip.maxX <= overflow.separator.maxX : tip.minX >= overflow.separator.minX {
                        continue
                    }
                }
                return .tip(pid, number)
            }
            // Without the saved order, overflow can only identify tips near the bar.
            // With an owner match, also catch a detached panel on the desktop,
            // excluding ordinary help inside the app's own document windows.
            if hiding != nil && !windows.contains(where: {
                $0[kCGWindowOwnerPID as String] as? pid_t == pid &&
                $0[kCGWindowLayer as String] as? Int == 0 &&
                bounds($0)?.intersects(tip) == true
            }) { return .tip(pid, number) }
        }
        return nil
    }

    @MainActor static func currentRisk(
        hiding: Set<pid_t>?, frames: AdaptiveSeparatorLayout.Frames? = nil, click: CGPoint? = nil
    ) -> Risk? {
        let bars = menuBars
        if let frames, pointerAtRisk(NSEvent.mouseLocation, bars: bars, frames: frames, click: click) {
            return .pointer
        }
        guard let top = NSScreen.screens.first?.frame.maxY,
              let windows = CGWindowListCopyWindowInfo(
                  [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
              ) as? [[String: Any]] else { return nil }
        return possibleTip(windows: windows, hiding: hiding, bars: bars, primaryTop: top,
                           overflow: hiding == nil ? frames : nil)
    }
}
