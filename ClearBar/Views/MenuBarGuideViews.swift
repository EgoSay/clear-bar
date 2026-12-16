// [INPUT]: 依赖 SwiftUI、MenuBarArrangementStatus
// [OUTPUT]: 提供 MenuBarGuideCard、ArrangementWarningView、PrivacyStrip、HairlineDivider、ShortcutKeycap
// [POS]: Views 层的共享说明与基础视觉组件，不包含产品状态机
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import SwiftUI

struct MenuBarGuideCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Hold ⌘ and drag icons to the left of the divider to hide them.", systemImage: "arrow.left.to.line")
            Label("Keep ClearBar and the icons you need on the right.", systemImage: "arrow.right.to.line")
            Label("Click to hide or show. Right-click for settings.", systemImage: "cursorarrow.click")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }
}

struct ArrangementWarningView: View {
    let status: MenuBarArrangementStatus

    var body: some View {
        if status == .invalid {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)

                Text("The separator is on the wrong side of ClearBar. Command-drag it so the ClearBar icon remains visible on its right.")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.orange.opacity(0.09))
            )
        }
    }
}

struct PrivacyStrip: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield")
                .font(.system(size: 10))
            Text("No Full Disk Access · No Accessibility · No Screen Recording")
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .foregroundStyle(.tertiary)
    }
}

struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(height: 1)
    }
}

struct ShortcutKeycap: View {
    let text: String
    var isEmphasized = false

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(isEmphasized ? Color.accentColor : .secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isEmphasized ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isEmphasized ? Color.accentColor.opacity(0.5) : Color.primary.opacity(0.08), lineWidth: 0.5)
            )
    }
}
