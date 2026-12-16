// [INPUT]: 显示器可用区域、ClearBar 自有状态项边界，以及用户授权读取的菜单栏排序。
// [OUTPUT]: 选择隐藏策略，解析分隔符两侧的应用，保护右侧图标和 ClearBar。
// [POS]: 不依赖 AppKit 窗口、权限和任务生命周期的布局规则。

import CoreGraphics
import Foundation

enum AdaptiveSeparatorLayout: Equatable {
    static let dividerWidth: CGFloat = 8
    static let controlName = "ClearBar.Adaptive.Control"
    static let dividerName = "ClearBar.Adaptive.Separator"

    case legacy(CGFloat)
    case overflow(CGFloat)
    case native

    struct Frames {
        let control: CGRect
        let separator: CGRect
        let rightToLeft: Bool

        var ready: Bool {
            !control.isEmpty && !separator.isEmpty && abs(control.midY - separator.midY) < 2
        }

        // Overflowed items can share the same trailing edge. Their frames
        // cannot establish order. Only the saved order can disambiguate them.
        var stacked: Bool {
            let edgeDelta = rightToLeft ? control.minX - separator.minX : control.maxX - separator.maxX
            return ready && abs(edgeDelta) < 2 && control.intersects(separator)
        }

        var ordered: Bool {
            rightToLeft ? separator.minX >= control.maxX - 2 : separator.maxX <= control.minX + 2
        }
    }

    // On 27 the divider has to overflow *itself*. A divider that fits on the
    // bar consumes its full width, even when its image and title are empty.
    static func choose(
        modern: Bool, screens: [CGRect], trailingArea: CGRect?, frames: Frames
    ) -> Self {
        guard modern else {
            let widest = screens.map(\.width).max() ?? 1728
            return .legacy(max(500, min(widest * 2, 10_000)))
        }
        // AppKit only gives us the active bar's frames. A second screen may
        // have space for the same divider, so no width is safe across both.
        guard screens.count == 1, let screen = screens.first,
              let area = trailingArea, !area.isEmpty, screen.contains(area),
              frames.ready, frames.ordered, area.contains(CGPoint(x: frames.separator.midX, y: frames.separator.midY)),
              area.contains(CGPoint(x: frames.control.midX, y: frames.control.midY))
        else { return .native }
        // Cover even an empty notch wing so closing another app cannot
        // uncover the spacer. Leave room for padding below the discard limit.
        let width = floor(screen.width / 2) - 40
        guard area.width + 16 < width else { return .native }
        return .overflow(width)
    }

    struct Order: Decodable {
        let positions: [String: Double]

        enum CodingKeys: String, CodingKey {
            case positions = "TrailingItemPreferredPositions"
        }

        struct Selection: Equatable {
            let hidden: Set<String>
            let visible: Set<String>
        }

        // The saved coordinate increases away from the trailing edge, even
        // when there is a notch. Never compare it with a global window origin.
        func selection(for owner: String) -> Selection? {
            let prefix = "status:\(owner)::"
            guard !owner.isEmpty,
                  let divider = positions[prefix + AdaptiveSeparatorLayout.dividerName],
                  let control = positions[prefix + AdaptiveSeparatorLayout.controlName],
                  divider.isFinite, control.isFinite, control >= 0, divider > control
            else { return nil }

            var hidden = Set<String>()
            var visible: Set<String> = [owner]
            for (key, position) in positions where key.hasPrefix("status:") {
                let item = key.dropFirst("status:".count)
                guard let separator = item.range(of: "::"), separator.upperBound < item.endIndex else { continue }
                let id = String(item[..<separator.lowerBound])
                guard !id.isEmpty else { continue }
                if position.isFinite && position > divider && !id.hasPrefix("com.apple.") {
                    hidden.insert(id)
                } else {
                    visible.insert(id)
                }
            }
            // macOS hides whole applications. A single right-side icon wins.
            return Selection(hidden: hidden.subtracting(visible), visible: visible)
        }
    }
}
