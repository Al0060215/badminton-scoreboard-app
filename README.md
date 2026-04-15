# 羽毛球比赛计分器 App

面向西南交通大学 SWJTU 羽毛球课程祝岷虹老师的分组对抗比赛表格需求开发。

一个面向 iPhone 的原生羽毛球比赛计分 App，使用 `SwiftUI` 开发，采用本地离线存储与像素风界面。

这个项目最初参考了原有网页版本的比赛逻辑，但当前实现已经是原生 App，不再依赖 `WKWebView` 承载主流程。

## Table of Contents

- [About The Project](#about-the-project)
- [Built With](#built-with)
- [Getting Started](#getting-started)
- [Usage](#usage)
- [Project Structure](#project-structure)
- [Current Status](#current-status)
- [Backup And Archive](#backup-and-archive)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)
- [Contact](#contact)
- [Acknowledgements](#acknowledgements)

## About The Project

这个 App 的目标是把羽毛球比赛的录分、结算、导出、备份和查看历史记录都放进手机里，尽量做到离线可用、操作简单、可快速上手。

主要特点：

- 原生 iPhone 记分页与像素风 UI
- 支持三局两胜比赛录入
- 默认 `21` 分制，可按单场修改为 `7` 分制、`11` 分制或其他自定义分制
- 支持正常比赛、我方缺席、对手缺席三种判定模式
- 本地保存当前录入状态与历史记录
- 支持 JSON 备份导出与导入恢复
- 支持循环赛总表 PDF 导出
- 支持积分榜、历史记录、总表摘要查看

## Built With

- `SwiftUI`
- `UIKit`
- `UniformTypeIdentifiers`
- 本地持久化：`UserDefaults`

## Getting Started

### Prerequisites

- Xcode
- iOS 16.0 及以上
- 建议真机运行

### Installation

1. 打开 [BadmintonScoreboard.xcodeproj](/Users/zhanghuaijun/Documents/羽毛球软件/BadmintonScoreboard.xcodeproj)
2. 选择 `BadmintonScoreboard` scheme
3. 连接 iPhone
4. 在 `Signing & Capabilities` 中选择你的 `Team`
5. 点击运行

### 真机安装说明

如果使用个人 Apple ID 进行签名，后续可能需要重新连接 Xcode 再次运行安装。

如果手机提示不受信任的开发者：

1. 打开 iPhone 的“设置”
2. 进入“通用”
3. 进入“VPN 与设备管理”
4. 信任对应的开发者证书

## Usage

这个 App 主要用于：

- 录入单场比赛比分
- 记录三局两胜赛制下的比赛过程
- 按不同分制进行结算
- 导入和导出 JSON 备份
- 导出循环赛总表 PDF
- 查看积分榜、历史记录和总表摘要

## Project Structure

```text
羽毛球软件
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
├── README.md
└── 项目收尾说明.md
```

说明：

- [ScoreboardWebView.swift](/Users/zhanghuaijun/Documents/羽毛球软件/BadmintonScoreboard/Web/ScoreboardWebView.swift)
  主要负责界面与像素风组件
- [WebViewStore.swift](/Users/zhanghuaijun/Documents/羽毛球软件/BadmintonScoreboard/Web/WebViewStore.swift)
  主要负责比赛数据、导入导出、结算逻辑与本地存储
- [ContentView.swift](/Users/zhanghuaijun/Documents/羽毛球软件/BadmintonScoreboard/App/ContentView.swift)
  负责挂载根视图、文件导入、分享面板、弹窗等系统能力

## Current Status

- 当前版本是单机本地版，不依赖云端服务
- 主要目标是保证比赛录入、结算、导出、备份在手机上稳定可用
- UI 已按像素风方向完成一轮定制

## Backup And Archive

项目可直接整体作为一个文件夹保存。

建议同时保留：

1. 原始工程文件夹 [BadmintonScoreboardiOS](/Users/zhanghuaijun/Desktop/BadmintonScoreboardiOS)
2. 压缩备份 [羽毛球比赛计分器 app.zip](/Users/zhanghuaijun/Desktop/羽毛球比赛计分器%20app.zip)

## Roadmap

- [x] 原生 iPhone 计分界面
- [x] 三局两胜比赛录入
- [x] JSON 备份导入导出
- [x] PDF 总表导出
- [x] 本地历史记录保存
- [ ] 增加更多比赛模板
- [ ] 增加更丰富的统计与排行维度
- [ ] 增加更完整的启动页和品牌化图标资源
- [ ] 增加数据导出格式选项

## Contributing

欢迎通过 Pull Request 改进比赛规则、统计能力、界面风格或导出体验。

如果你要改代码或资源，建议先在 Xcode 里本地验证 App 是否能正常编译和运行。

## License

Distributed under the MIT License. See `LICENSE` for more information.

## Contact

如果你在维护这个项目，可以把这里改成你的联系方式或仓库链接。

## Acknowledgements

- Apple SwiftUI
- `WKWebView`
- 西南交大羽毛球比赛场景
- `shaojintian/Best_README_template`
