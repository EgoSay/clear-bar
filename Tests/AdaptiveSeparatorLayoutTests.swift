// [INPUT]: macOS 27.3 双屏实测位置、模拟的菜单栏偏好与窗口元数据。
// [OUTPUT]: 验证隐藏策略、应用分组、悬停判断和等待时序，不读取或改动真实菜单栏。
// [POS]: 由 make test 运行的独立回归测试。

import CoreGraphics
import Foundation

@main
struct AdaptiveSeparatorLayoutTests {
    typealias Layout = AdaptiveSeparatorLayout

    static func main() throws {
        try classification()
        strategy()
        hoverTiming()
        pointer()
        tooltips()
        print("Passed: compact layouts, display changes, mirrored bars, saved order, protected icons and hover safeguards")
    }

    static func hoverTiming() {
        var guardState = MenuBarHoverGuard()
        precondition(guardState.decision(at: 0, busy: false) == .ready)
        precondition(guardState.decision(at: 10, busy: true) == .wait)
        precondition(guardState.decision(at: 11, busy: false) == .wait)
        precondition(guardState.decision(at: 11.1, busy: true) == .wait)
        precondition(guardState.decision(at: 11.3, busy: false) == .wait)
        precondition(guardState.decision(at: 11.6, busy: false) == .ready)
        // An order refresh can find a different item under the pointer.
        precondition(guardState.decision(at: 14.9, busy: true) == .wait)
        precondition(guardState.decision(at: 15, busy: true) == .leaveExpanded)
        var next = MenuBarHoverGuard()
        precondition(next.decision(at: 15.1, busy: false) == .ready)
    }

    static let bars = [CGRect(x: 0, y: 915, width: 1512, height: 30),
                       CGRect(x: 1512, y: 968, width: 1920, height: 30)]

    static func pointer() {
        let ltr = Layout.Frames(control: CGRect(x: 1073, y: 915, width: 38, height: 30),
                                separator: CGRect(x: 1049, y: 915, width: 24, height: 30), rightToLeft: false)
        let rtl = Layout.Frames(control: ltr.control, separator: ltr.separator.offsetBy(dx: 62, dy: 0),
                                rightToLeft: true)
        let unknown = Layout.Frames(control: .zero, separator: .zero, rightToLeft: false)
        func risk(_ x: CGFloat, _ y: CGFloat, _ frames: Layout.Frames, click: CGPoint? = nil) -> Bool {
            MenuBarHoverGuard.pointerAtRisk(CGPoint(x: x, y: y), bars: bars, frames: frames, click: click)
        }
        precondition(risk(1010, 934, ltr))
        precondition(!risk(1010, 910, ltr))
        precondition(!risk(1060, 933, ltr) && !risk(1080, 933, ltr))
        precondition(!risk(1200, 933, ltr) && risk(1200, 933, rtl))
        precondition(!risk(1010, 934, rtl))
        precondition(risk(2600, 978, ltr) && risk(2600, 978, unknown))
        let click = CGPoint(x: 2600, y: 978)
        precondition(!risk(2600, 978, ltr, click: click))
        precondition(risk(2570, 978, ltr, click: click))
    }

    static func tooltips() {
        typealias Row = [String: Any]
        func window(_ layer: Int, _ x: CGFloat, _ y: CGFloat, owner: pid_t = 123) -> Row {
            let rect = CGRect(x: x, y: y, width: 135, height: 21)
            return [kCGWindowLayer as String: layer, kCGWindowOwnerPID as String: owner, kCGWindowNumber as String: CGWindowID(42),
                    kCGWindowBounds as String: rect.dictionaryRepresentation]
        }
        func busy(_ windows: [Row], _ hiding: Set<pid_t>? = [123]) -> Bool {
            MenuBarHoverGuard.possibleTip(windows: windows, hiding: hiding, bars: bars, primaryTop: 945) != nil
        }
        let inBar = window(103, 920, 43)
        let detached = window(103, 505, 259)
        precondition(busy([inBar]) && busy([detached]))
        precondition(!busy([inBar], [234]) && !busy([window(101, 920, 43)]))
        precondition(!busy([detached, window(0, 505, 259)]))
        precondition(busy([window(0, 505, 259, owner: 234), detached]))
        precondition(!busy([[:]]) && !busy([]))
        precondition(!busy([detached], nil))
        precondition(busy([inBar], nil) && busy([window(103, 2210, -9)], nil))
        let frames = Layout.Frames(control: CGRect(x: 1100, y: 915, width: 38, height: 30),
                                   separator: CGRect(x: 1076, y: 915, width: 24, height: 30), rightToLeft: false)
        let right = window(103, 1200, 43)
        precondition(MenuBarHoverGuard.possibleTip(
            windows: [right], hiding: nil, bars: bars, primaryTop: 945, overflow: frames
        ) == nil)
        precondition(MenuBarHoverGuard.possibleTip(
            windows: [right, inBar], hiding: nil, bars: bars, primaryTop: 945, overflow: frames
        ) == .tip(123, 42))
        var invisible = inBar
        invisible[kCGWindowAlpha as String] = 0.0
        precondition(!busy([invisible]))
    }

    static func classification() throws {
        let app = "example.ClearBar"
        let control = "status:\(app)::ClearBar.Adaptive.Control"
        let separator = "status:\(app)::ClearBar.Adaptive.Separator"
        let saved: [String: Double] = [
            "module:Clock": 0,
            "status:right.app::Marker": 285,
            control: 323, separator: 361,
            "status:left.app::Marker": 385,
            "status:\(app)::ClearBar.Adaptive.Witness": 423,
            "status:split.app::network": 440,
            "status:split.app::cpu": 270,
            "status:tie.app::icon": 361,
            "status:com.apple.TextInputMenuAgent::Item-0": 800,
            "status:multi.app::one": 510,
            "status:multi.app::two": 555,
            "status:bad::": 600,
            "status:::missing": 610,
            "not-status:invalid::item": 620
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: ["TrailingItemPreferredPositions": saved], format: .binary, options: 0
        )
        let order = try PropertyListDecoder().decode(Layout.Order.self, from: data)
        guard let selection = order.selection(for: app) else { preconditionFailure("Missing saved divider") }
        precondition(selection.hidden == ["left.app", "multi.app"])
        precondition(selection.visible == [app, "right.app", "split.app", "tie.app", "com.apple.TextInputMenuAgent"])
        precondition(order.selection(for: "other.app") == nil)

        // Read the current order on each collapse, including a change of side.
        var moved = saved
        moved["status:left.app::Marker"] = 120
        moved["status:right.app::Marker"] = 720
        let updated = Layout.Order(positions: moved).selection(for: app)
        precondition(updated?.hidden == ["right.app", "multi.app"])
        for invalid: Double? in [nil, 323, 290, .infinity, .nan] {
            moved[separator] = invalid
            precondition(Layout.Order(positions: moved).selection(for: app) == nil)
        }
        let bad = try PropertyListSerialization.data(
            fromPropertyList: ["TrailingItemPreferredPositions": ["foo": "wrong type"]], format: .xml, options: 0
        )
        precondition((try? PropertyListDecoder().decode(Layout.Order.self, from: bad)) == nil)
    }

    static func strategy() {
        let internalScreen = CGRect(x: 0, y: 0, width: 1512, height: 945)
        let external = CGRect(x: 1512, y: -82, width: 1920, height: 1080)
        let dual = [internalScreen, external]
        let rightArea = CGRect(x: 850, y: 915, width: 662, height: 30)
        func positions(_ separator: CGFloat, _ control: CGFloat, rtl: Bool = false) -> Layout.Frames {
            Layout.Frames(
                control: CGRect(x: control, y: 915, width: 38, height: 30),
                separator: CGRect(x: separator, y: 915, width: 24, height: 30),
                rightToLeft: rtl
            )
        }
        let ltr = positions(1049, 1073)
        precondition(ltr.ready && ltr.ordered)
        let overflowed = positions(722, 708)
        precondition(overflowed.stacked && !overflowed.ordered)
        precondition(Layout.choose(modern: true, screens: dual, trailingArea: rightArea, frames: overflowed) == .native)
        precondition(!positions(1130, 1073).ordered && !positions(1130, 1073).stacked)
        precondition(!Layout.Frames(control: .zero, separator: .zero, rightToLeft: false).ready)
        precondition(Layout.choose(modern: false, screens: dual, trailingArea: nil, frames: ltr) == .legacy(3840))
        // A width that safely overflows on the laptop can leave a wide gap on the monitor.
        precondition(Layout.choose(modern: true, screens: dual, trailingArea: rightArea, frames: ltr) == .native)
        precondition(Layout.choose(modern: true, screens: [external], trailingArea: nil, frames: ltr) == .native)
        precondition(Layout.choose(modern: true, screens: [], trailingArea: nil, frames: ltr) == .native)
        for rtl in [false, true] {
            let frames = rtl ? positions(439, 401, rtl: true) : ltr
            let area = rtl ? rightArea.offsetBy(dx: -850, dy: 0) : rightArea
            guard case .overflow(let width) = Layout.choose(
                modern: true, screens: [internalScreen], trailingArea: area, frames: frames
            ) else { preconditionFailure("Expected safe overflow on a single notched screen") }
            precondition(width > area.width && width + 16 < internalScreen.width / 2)
        }
        let oversized = CGRect(x: 200, y: 915, width: 1312, height: 30)
        precondition(Layout.choose(modern: true, screens: [internalScreen], trailingArea: oversized, frames: ltr) == .native)
        precondition(Layout.dividerWidth <= 10)
    }
}
