// [INPUT]: 用户在系统打开面板中选择的菜单栏位置文件及只读书签。
// [OUTPUT]: 菜单栏顺序快照，取消时不修改状态。
// [POS]: 仅在 macOS 27 无法保证分隔符溢出时读取，绝不写入系统偏好。

import AppKit

@MainActor
final class MenuBarOrderAccess {
    private static var bookmarkKey: String {
        #if DEBUG
        if CommandLine.arguments.contains("--order-fixture") { return "testMenuBarOrderBookmark" }
        #endif
        return "menuBarOrderReadBookmark"
    }
    private var panel: NSOpenPanel?

    // NSHomeDirectory() resolves to the app's sandbox container.
    private static var orderFile: URL? {
        #if DEBUG
        if CommandLine.arguments.contains("--order-fixture") {
            return URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("tmp/clearbar-test-order.plist")
        }
        #endif
        guard let directory = getpwuid(getuid())?.pointee.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: directory), isDirectory: true)
            .appendingPathComponent("Library/Group Containers/com.apple.MenuBar/Library/Preferences/com.apple.MenuBar.plist")
    }

    #if DEBUG
    var pickerReady: Bool {
        guard let url = panel?.directoryURL, let orderFile = Self.orderFile else { return false }
        return url.standardizedFileURL.path == orderFile.deletingLastPathComponent().path
    }
    #endif

    func cancel() {
        panel?.cancel(nil)
        panel = nil
    }

    static var hasBookmark: Bool { UserDefaults.standard.data(forKey: bookmarkKey) != nil }

    static func forget() {
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
    }

    func read(allowPrompt: Bool) async throws -> AdaptiveSeparatorLayout.Order {
        try Task.checkCancellation()
        guard let expected = Self.orderFile else { throw ClearBarError.orderUnavailable }
        if let bookmark = UserDefaults.standard.data(forKey: Self.bookmarkKey) {
            var stale = false
            if let url = try? URL(
                resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI, .withoutMounting],
                relativeTo: nil, bookmarkDataIsStale: &stale
            ), url.standardizedFileURL == expected, url.startAccessingSecurityScopedResource() {
                defer { url.stopAccessingSecurityScopedResource() }
                let order: AdaptiveSeparatorLayout.Order
                do {
                    order = try readFile(url)
                } catch {
                    Self.forget()
                    throw error
                }
                if stale { try? saveBookmark(for: url) }
                return order
            }
            Self.forget()
        }

        guard allowPrompt else { throw ClearBarError.orderUnavailable }
        #if DEBUG
        if CommandLine.arguments.contains("--order-fixture") {
            try saveBookmark(for: expected)
            return try readFile(expected)
        }
        #endif
        let picker = NSOpenPanel()
        picker.directoryURL = expected.deletingLastPathComponent()
        picker.canChooseDirectories = false
        picker.canChooseFiles = true
        picker.allowsMultipleSelection = false
        picker.resolvesAliases = false
        picker.message = L10n.string("Select com.apple.MenuBar.plist so ClearBar can read the icon order. Only this file is used, read-only.")
        picker.prompt = L10n.string("Read Icon Order")
        panel = picker
        defer { if panel === picker { panel = nil } }
        NSApp.activate(ignoringOtherApps: true)
        guard await picker.begin() == .OK, let url = picker.url else { throw CancellationError() }
        defer { url.stopAccessingSecurityScopedResource() }
        try Task.checkCancellation()
        guard url.standardizedFileURL == expected else { throw ClearBarError.orderUnavailable }
        let order = try readFile(url)
        try saveBookmark(for: url)
        return order
    }

    private func readFile(_ url: URL) throws -> AdaptiveSeparatorLayout.Order {
        guard let data = try? Data(contentsOf: url),
              let order = try? PropertyListDecoder().decode(AdaptiveSeparatorLayout.Order.self, from: data)
        else { throw ClearBarError.orderUnavailable }
        return order
    }

    private func saveBookmark(for url: URL) throws {
        let data = try url.bookmarkData(
            options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
            includingResourceValuesForKeys: nil, relativeTo: nil
        )
        UserDefaults.standard.set(data, forKey: Self.bookmarkKey)
    }
}
