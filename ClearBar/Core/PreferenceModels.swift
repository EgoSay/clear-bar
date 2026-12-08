// [INPUT]: 依赖 Foundation 的 Locale/Bundle/UserDefaults 与 SwiftUI 的 LocalizedStringKey
// [OUTPUT]: 提供 AppLanguageMode、L10n、AutoRehideOption、AppThemeMode
// [POS]: Core 层的用户偏好值对象，不持有菜单栏几何状态
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import Foundation
import SwiftUI

nonisolated enum AppLanguageMode: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    static let storageKey = "appLanguageMode"

    var id: String { rawValue }

    var locale: Locale {
        switch self {
        case .system: .autoupdatingCurrent
        case .english: Locale(identifier: "en")
        case .simplifiedChinese: Locale(identifier: "zh-Hans")
        }
    }

    var localizedBundle: Bundle {
        switch self {
        case .system:
            return .main
        case .english, .simplifiedChinese:
            if let path = Bundle.main.path(forResource: rawValue, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                return bundle
            }
            return .main
        }
    }

    var localizedKey: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        }
    }
}

nonisolated enum L10n {
    static func string(_ key: String.LocalizationValue) -> String {
        let saved = UserDefaults.standard.string(forKey: AppLanguageMode.storageKey)
        let mode = saved.flatMap(AppLanguageMode.init(rawValue:)) ?? .system
        return String(localized: key, bundle: mode.localizedBundle, locale: mode.locale)
    }
}

enum AutoRehideOption: Int, CaseIterable, Identifiable, Sendable {
    case seconds15 = 15
    case seconds30 = 30
    case seconds60 = 60
    case manual = 0

    var id: Int { rawValue }

    var localizedKey: LocalizedStringKey {
        switch self {
        case .seconds15: "Hide after 15s"
        case .seconds30: "Hide after 30s"
        case .seconds60: "Hide after 60s"
        case .manual: "Manual"
        }
    }
}

enum AppThemeMode: String, CaseIterable, Identifiable, Sendable {
    case auto = "auto"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var localizedKey: LocalizedStringKey {
        switch self {
        case .auto: "Auto"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}
