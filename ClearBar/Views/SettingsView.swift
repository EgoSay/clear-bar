// [INPUT]: 依赖 ClearBarStore 的偏好与更新状态、ProjectInfo 的公开链接、SwiftUI 组件
// [OUTPUT]: 提供设置页面与快捷键录制控件，保留读屏说明，不注册悬停文案
// [POS]: Views 层的设置交互，不负责持久化细节与系统注册逻辑
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import AppKit
import Carbon
import SwiftUI

struct SettingsView: View {
    @Bindable var store: ClearBarStore
    let onClose: () -> Void

    @State private var isCloseHovered = false
    @State private var hoveredRowID: String?
    @State private var showsShortcutModifierHint = false

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)

            HairlineDivider()

            VStack(alignment: .leading, spacing: 12) {
                settingsSection(title: "General") {
                    VStack(spacing: 0) {
                        launchAtLoginRow
                        HairlineDivider().padding(.leading, 40)
                        appearanceRow
                        HairlineDivider().padding(.leading, 40)
                        languageRow
                        if store.hasOrderAccess {
                            HairlineDivider().padding(.leading, 40)
                            Button("Forget Icon Order File Access") { store.forgetOrderAccess() }
                                .buttonStyle(.link)
                                .font(.system(size: 12))
                                .settingsRowPadding()
                        }
                    }
                }

                settingsSection(title: "Shortcuts & Peek") {
                    VStack(spacing: 0) {
                        shortcutRow
                        HairlineDivider().padding(.leading, 40)
                        autoHideRow
                    }
                }

                settingsSection(title: "About") {
                    VStack(spacing: 0) {
                        updateRow
                        HairlineDivider().padding(.leading, 40)
                        linkRow(id: "github", icon: "chevron.left.forwardslash.chevron.right", title: "Project on GitHub", detail: ProjectInfo.repositoryName, url: ProjectInfo.repositoryURL)
                        HairlineDivider().padding(.leading, 40)
                        linkRow(id: "upstream", icon: "arrow.triangle.branch", title: "Original Project", detail: ProjectInfo.upstreamRepositoryName, url: ProjectInfo.upstreamRepositoryURL)
                        HairlineDivider().padding(.leading, 40)
                        linkRow(id: "author", icon: "person", title: "Author", detail: ProjectInfo.authorName, url: ProjectInfo.authorURL)
                        HairlineDivider().padding(.leading, 40)
                        linkRow(id: "license", icon: "doc.text", title: "License", detail: "MIT", url: ProjectInfo.licenseURL)
                    }
                }
            }
            .padding(12)

            HairlineDivider()

            HStack {
                Text("ClearBar v\(appVersion)")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                Spacer()
                Button("Quit ClearBar") {
                    store.prepareForTermination()
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private var header: some View {
        HStack {
            Text("Settings")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isCloseHovered ? .primary : .secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.primary.opacity(isCloseHovered ? 0.08 : 0))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { isCloseHovered = $0 }
            .animation(.easeOut(duration: 0.15), value: isCloseHovered)
            .accessibilityLabel("Back")
        }
    }

    private var launchAtLoginRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "power")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            Text("Launch at Login")
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 8)

            Toggle("", isOn: Binding(
                get: { store.launchAtLoginEnabled },
                set: { store.setLaunchAtLogin($0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
        .settingsRowPadding()
    }

    private var appearanceRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            Text("Appearance")
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 8)

            Picker("", selection: $store.themeMode) {
                ForEach(AppThemeMode.allCases) { mode in
                    Text(mode.localizedKey).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.mini)
            .frame(width: 124)
        }
        .settingsRowPadding()
    }

    private var languageRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "globe")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            Text("Language")
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 8)

            Picker("", selection: $store.languageMode) {
                ForEach(AppLanguageMode.allCases) { mode in
                    Text(mode.localizedKey).tag(mode)
                }
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 96)
        }
        .settingsRowPadding()
    }

    private var shortcutRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "command")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)

                Text("Clean Mode Shortcut")
                    .font(.system(size: 13, weight: .medium))

                Spacer(minLength: 8)

                ShortcutRecorderControl(
                    store: store,
                    showsModifierHint: $showsShortcutModifierHint
                )
            }

            if showsShortcutModifierHint {
                Text("Use at least one modifier key.")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .padding(.leading, 28)
            } else if let shortcutError = store.shortcutErrorMessage {
                Text(verbatim: shortcutError)
                    .font(.system(size: 10))
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .padding(.leading, 28)
            }
        }
        .settingsRowPadding()
    }

    private var autoHideRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            Text("Quick Peek Duration")
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 8)

            Picker("", selection: $store.autoRehide) {
                ForEach(AutoRehideOption.allCases) { option in
                    Text(option.localizedKey).tag(option)
                }
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 112)
        }
        .settingsRowPadding()
    }

    private var updateRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.down.circle")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text("Check for Updates")
                    .font(.system(size: 13, weight: .medium))
                if let status = updateStatusLabel {
                    status
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            if case .available(let release) = store.updateState {
                Button("View Release") {
                    store.openReleasePage(release)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            } else {
                Button("Check") {
                    store.checkForUpdates()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(store.updateState == .checking)
            }
        }
        .settingsRowPadding()
    }

    private var updateStatusLabel: Text? {
        switch store.updateState {
        case .idle: nil
        case .checking: Text("Checking…")
        case .upToDate: Text("You're up to date")
        case .available(let release): Text("Version \(release.version) is available")
        case .failed(let message): Text(verbatim: message)
        }
    }

    private func linkRow(id: String, icon: String, title: LocalizedStringKey, detail: String, url: URL) -> some View {
        let isHovered = hoveredRowID == id

        return Button {
            NSWorkspace.shared.open(url)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)

                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)

                Spacer(minLength: 8)

                Text(verbatim: detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isHovered ? .primary : .secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 38)
            .background(Color.primary.opacity(isHovered ? 0.055 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredRowID = hovering ? id : (hoveredRowID == id ? nil : hoveredRowID)
        }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .accessibilityHint(Text(verbatim: url.absoluteString))
    }

    private func settingsSection<Content: View>(title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            content()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(0.045))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(0.07), lineWidth: 1)
                )
        }
    }
}

private struct ShortcutRecorderControl: View {
    @Bindable var store: ClearBarStore
    @Binding var showsModifierHint: Bool

    @State private var isRecording = false
    @State private var keyMonitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                toggleRecording()
            } label: {
                ShortcutKeycap(
                    text: isRecording ? "Press keys…" : store.keyboardShortcut.displayString,
                    isEmphasized: isRecording
                )
            }
            .buttonStyle(.plain)
            .accessibilityHint(isRecording ? "Press a shortcut, or Escape to cancel" : "Click to record a new shortcut")
            .onDisappear {
                stopRecording()
            }

            Button {
                showsModifierHint = false
                store.resetKeyboardShortcut()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isRecording || store.keyboardShortcut == .default)
            .opacity(isRecording || store.keyboardShortcut == .default ? 0.35 : 1)
            .accessibilityLabel("Reset to Control+Option+H")
        }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        showsModifierHint = false
        store.shortcutErrorMessage = nil
        isRecording = true

        store.setShortcutRecordingActive(true)
        guard let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { event in
            handleKeyDown(event)
            return nil
        }) else {
            isRecording = false
            store.setShortcutRecordingActive(false)
            return
        }
        keyMonitor = monitor
    }

    private func handleKeyDown(_ event: NSEvent) {
        if UInt32(event.keyCode) == UInt32(kVK_Escape) {
            stopRecording()
            return
        }

        guard let shortcut = KeyboardShortcut(event: event) else {
            showsModifierHint = true
            return
        }

        showsModifierHint = false
        _ = store.updateKeyboardShortcut(shortcut)
        stopRecording()
    }

    private func stopRecording() {
        guard isRecording || keyMonitor != nil else { return }

        isRecording = false
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        store.setShortcutRecordingActive(false)
    }
}

private extension View {
    func settingsRowPadding() -> some View {
        padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 38)
    }
}
