// [INPUT]: 依赖 SwiftUI 与 MenuBarArrangementStatus
// [OUTPUT]: 提供 MenuBarGuideCard、ArrangementWarningView、PrivacyStrip、HairlineDivider、ShortcutKeycap
// [POS]: Views 层的共享说明与基础视觉组件，不包含产品状态机
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import SwiftUI

struct MenuBarGuideCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("One-time setup", systemImage: "rectangle.lefthalf.inset.filled")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            GuideStepRow(
                number: "1",
                text: "Keep ClearBar visible, then Command-drag the thin separator in the menu bar."
            )
            GuideStepRow(
                number: "2",
                text: "Put icons you want to hide on the separator's left. Keep ClearBar and must-see icons on its right."
            )
            GuideStepRow(
                number: "3",
                text: "New app icons usually appear on the left, so they join the hidden zone automatically."
            )
            GuideStepRow(
                number: "4",
                text: "Left-click ClearBar to hide or restore. Right-click it to open this panel."
            )
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.065), lineWidth: 1)
        )
    }
}

private struct GuideStepRow: View {
    let number: String
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(number)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.primary.opacity(0.07)))

            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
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
