// [INPUT]: 依赖 ClearBarStore 的状态机和 MenuBarGuideViews
// [OUTPUT]: 提供带读屏标签的 PopoverRootView 主弹窗，不注册悬停文案
// [POS]: Views 层的主交互页面，只表达状态并调用 Store，不直接操作 NSStatusItem
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import SwiftUI

struct PopoverRootView: View {
    @Bindable var store: ClearBarStore

    @State private var isShowingSettings = false
    @State private var isPrimaryHovered = false
    @State private var isSettingsHovered = false

    var body: some View {
        ZStack(alignment: .top) {
            if isShowingSettings {
                SettingsView(store: store) {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                        isShowingSettings = false
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
            } else {
                mainPage
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
        .frame(width: 344)
        .clipped()
        .environment(\.locale, store.languageMode.locale)
        .preferredColorScheme(preferredColorScheme)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isShowingSettings)
        .onAppear {
            store.applyAppearance()
            store.refreshArrangementStatus()
        }
    }

    private var preferredColorScheme: ColorScheme? {
        switch store.themeMode {
        case .auto: nil
        case .light: .light
        case .dark: .dark
        }
    }

    private var mainPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerView
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)

            primaryCard
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

            if let error = store.errorMessage {
                errorBanner(error)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }

            ArrangementWarningView(status: store.arrangementStatus)
                .padding(.horizontal, 12)
                .padding(.bottom, store.arrangementStatus == .invalid ? 8 : 0)

            MenuBarGuideCard()
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .disabled(store.isAdjustingLayout)

            HairlineDivider()

            HStack {
                PrivacyStrip()
                Spacer()
                Text("macOS 15+")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.quaternary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private var headerView: some View {
        HStack(spacing: 8) {
            Image("BrandLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)

            Text("ClearBar")
                .font(.system(size: 14, weight: .semibold))

            Spacer()

            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    isShowingSettings = true
                }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSettingsHovered ? .primary : .secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.primary.opacity(isSettingsHovered ? 0.08 : 0))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { isSettingsHovered = $0 }
            .animation(.easeOut(duration: 0.15), value: isSettingsHovered)
            .accessibilityLabel("Settings")
        }
    }

    private var primaryCard: some View {
        VStack(spacing: 0) {
            Button {
                store.toggleCleanMode()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: statusIconName)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isPrimaryHovered ? .primary : .secondary)
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(statusTitle)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)

                        Text(statusSubtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Text(primaryActionTitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.accentColor)

                    ShortcutKeycap(text: store.keyboardShortcut.displayString)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(isPrimaryHovered ? 0.085 : 0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(isPrimaryHovered ? 0.12 : 0.07), lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { isPrimaryHovered = $0 }
            .animation(.easeOut(duration: 0.15), value: isPrimaryHovered)

            if store.isCleanMode {
                quickPeekRow
                    .padding(.top, 8)
            }
        }
    }

    private var quickPeekRow: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            HStack(spacing: 8) {
                Image(systemName: "timer")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                if store.isQuickPeekActive {
                    if let seconds = store.remainingSeconds(at: context.date) {
                        Text("Hiding in \(seconds)s")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                            .monospacedDigit()
                    } else {
                        Text("Shown until you hide it")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                    }
                } else {
                    Text("Quick Peek")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                Menu {
                    ForEach(AutoRehideOption.allCases) { option in
                        Button {
                            store.autoRehide = option
                        } label: {
                            if store.autoRehide == option {
                                Label(option.localizedKey, systemImage: "checkmark")
                            } else {
                                Text(option.localizedKey)
                            }
                        }
                    }
                } label: {
                    Text(store.autoRehide.localizedKey)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityHint("Change how long revealed icons stay visible")

                Button(store.isQuickPeekActive ? "Hide Now" : "Peek") {
                    if store.isQuickPeekActive {
                        store.enterCleanMode()
                    } else {
                        store.quickPeek()
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(store.isQuickPeekActive ? 0.1 : 0.055))
            )
        }
    }

    private var statusIconName: String {
        if store.isAdjustingLayout { return "hourglass" }
        if store.isQuickPeekActive { return "eye" }
        return store.isCleanMode ? "eye.slash" : "eye"
    }

    private var statusTitle: LocalizedStringKey {
        if store.isAdjustingLayout { return "Adjusting layout" }
        if store.isQuickPeekActive { return "Quick Peek" }
        return store.isCleanMode ? "Clean Mode On" : "Clean Mode Off"
    }

    private var statusSubtitle: LocalizedStringKey {
        if store.isAdjustingLayout { return "Click again to cancel" }
        if store.isQuickPeekActive { return "Hidden-zone icons are temporarily visible" }
        return store.isCleanMode
            ? "Icons left of the separator are hidden"
            : "Hidden-zone icons are visible"
    }

    private var primaryActionTitle: LocalizedStringKey {
        if store.isAdjustingLayout { return "Cancel" }
        if store.isQuickPeekActive { return "Hide Now" }
        return store.isCleanMode ? "Show" : "Hide"
    }

    private func errorBanner(_ error: String) -> some View {
        Text(error)
            .font(.system(size: 11))
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
