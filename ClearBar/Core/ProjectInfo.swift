// [INPUT]: 依赖 Foundation 的 URL
// [OUTPUT]: 提供 ProjectInfo 的项目与作者公开链接
// [POS]: Core 层的静态项目事实，不承载运行时状态
// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

import Foundation

/// 项目与作者的公开信息（设置页「关于」使用）
nonisolated enum ProjectInfo {
    /// 本仓库（macOS 15 几何隐藏版），更新检查与项目链接共用
    static let repositoryName = "EgoSay/clear-bar"
    static let repositoryURL = URL(string: "https://github.com/\(repositoryName)")!
    static let licenseURL = URL(string: "https://github.com/\(repositoryName)/blob/main/LICENSE")!

    /// 原始作者与上游仓库（macOS 26/27 原生后端版）的署名信息
    static let authorName = "Marco Lee"
    static let authorHandle = "limingming66"
    static let authorURL = URL(string: "https://github.com/\(authorHandle)")!
    static let upstreamRepositoryName = "\(authorHandle)/clear-bar"
    static let upstreamRepositoryURL = URL(string: "https://github.com/\(upstreamRepositoryName)")!
}
