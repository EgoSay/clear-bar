// [INPUT]: 依赖 Foundation 的 URL
// [OUTPUT]: 提供 ProjectInfo 的项目与作者公开链接
// [POS]: Core 层的静态项目事实，不承载运行时状态
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import Foundation

/// 项目与作者的公开信息（设置页「关于」使用）
nonisolated enum ProjectInfo {
    static let authorName = "Marco Lee"
    static let authorHandle = "limingming66"
    static let repositoryName = "\(authorHandle)/clear-bar"

    static let repositoryURL = URL(string: "https://github.com/\(repositoryName)")!
    static let authorURL = URL(string: "https://github.com/\(authorHandle)")!
    static let licenseURL = URL(string: "https://github.com/\(repositoryName)/blob/main/LICENSE")!
}
