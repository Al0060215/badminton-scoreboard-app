# 羽毛球比赛计分器 App

一个面向 iPhone 的原生羽毛球比赛计分 App，使用 `SwiftUI` 开发，采用本地离线存储与像素风界面。

这个项目最初参考了原有网页版本的比赛逻辑，但当前实现已经是原生 App，不再依赖 `WKWebView` 承载主流程。

## 功能概览

- 原生 iPhone 记分页与像素风 UI
- 支持三局两胜比赛录入
- 默认 `21` 分制，可按单场修改为 `7` 分制、`11` 分制或其他自定义分制
- 支持正常比赛、我方缺席、对手缺席三种判定模式
- 本地保存当前录入状态与历史记录
- 支持 JSON 备份导出与导入恢复
- 支持循环赛总表 PDF 导出
- 支持积分榜、历史记录、总表摘要查看

## 技术栈

- `SwiftUI`
- `UIKit`
- `UniformTypeIdentifiers`
- 本地持久化：`UserDefaults`

## 运行环境

- Xcode
- iOS 16.0 及以上
- 建议真机运行

## 如何打开项目

1. 打开 [BadmintonScoreboard.xcodeproj](/Users/zhanghuaijun/Desktop/BadmintonScoreboardiOS/BadmintonScoreboard.xcodeproj)
2. 选择 `BadmintonScoreboard` scheme
3. 连接 iPhone
4. 在 `Signing & Capabilities` 中选择你的 `Team`
5. 点击运行

## 真机安装说明

如果使用个人 Apple ID 进行签名，后续可能需要重新连接 Xcode 再次运行安装。

如果手机提示不受信任的开发者：

1. 打开 iPhone 的“设置”
2. 进入“通用”
3. 进入“VPN 与设备管理”
4. 信任对应的开发者证书

## 项目结构

```text
BadmintonScoreboardiOS
├── BadmintonScoreboard.xcodeproj
├── BadmintonScoreboard
│   ├── App
│   │   ├── BadmintonScoreboardApp.swift
│   │   └── ContentView.swift
│   ├── Web
│   │   ├── ScoreboardWebView.swift
│   │   └── WebViewStore.swift
│   ├── Resources
│   │   └── Assets.xcassets
│   └── Info.plist
├── 羽毛球比赛记分器-电脑版.html
└── 项目收尾说明.md
```

说明：

- [ScoreboardWebView.swift](/Users/zhanghuaijun/Desktop/BadmintonScoreboardiOS/BadmintonScoreboard/Web/ScoreboardWebView.swift)
  主要负责界面与像素风组件
- [WebViewStore.swift](/Users/zhanghuaijun/Desktop/BadmintonScoreboardiOS/BadmintonScoreboard/Web/WebViewStore.swift)
  主要负责比赛数据、导入导出、结算逻辑与本地存储
- [ContentView.swift](/Users/zhanghuaijun/Desktop/BadmintonScoreboardiOS/BadmintonScoreboard/App/ContentView.swift)
  负责挂载根视图、文件导入、分享面板、弹窗等系统能力

## 当前实现说明

- 当前版本是单机本地版，不依赖云端服务
- 主要目标是保证比赛录入、结算、导出、备份在手机上稳定可用
- UI 已按像素风方向完成一轮定制

## 备份与归档

项目可直接整体作为一个文件夹保存。

建议同时保留：

1. 原始工程文件夹 [BadmintonScoreboardiOS](/Users/zhanghuaijun/Desktop/BadmintonScoreboardiOS)
2. 压缩备份 [羽毛球比赛计分器 app.zip](/Users/zhanghuaijun/Desktop/羽毛球比赛计分器%20app.zip)

## 后续可扩展方向

- 增加更多比赛模板
- 增加更丰富的统计与排行维度
- 增加更完整的启动页与品牌化图标资源
- 增加数据导出格式选项
