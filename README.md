# ESJ NEXT

面向 Android 与 iOS/iPadOS 的本地电子书阅读应用。Alpha.6.1 是 Android ARM64 内测候选。原创界面基于 Flutter 和 liquid_glass_widgets，阅读核心沿用 Anx Reader 与 Foliate-js。

- 首页提供继续阅读、最近阅读、统计、笔记及 AI 入口。
- 书库支持本地导入、排序、阅读状态与标签筛选、同步以及阅读；独立搜索按本地书名和作者筛选。
- 设置中可登录 ESJ Zone 并查看账户资料。书城可浏览和搜索 ESJ Zone 的线上书目，查看简介与目录，并将作品入口保存到在线书库。

## 后续方向

保持 ESJ Helper 为独立工程。后续按真机反馈评估在线章节、统一书库、有界缓存、离线下载和 EPUB/TXT 导出。

## 构建与验收

- [上游版本与许可证](docs/UPSTREAM.md)
- [Alpha.6.1 书城修复与验收](docs/ALPHA-6.1.md)
- [Alpha.6 在线书城与验收](docs/ALPHA-6.md)
- [Alpha.5 账户接入与验收](docs/ALPHA-5.md)
- [Alpha.4 工程清理与验收](docs/ALPHA-4.md)
- [Alpha.3 变更与真机清单](docs/ALPHA-3.md) · [Alpha.2 验收](docs/ALPHA-2.md)
- [工作约定](AGENTS.md) · [初始路线图](docs/BOOTSTRAP.md)

Android 测试包使用独立 applicationId `io.github.mr233333.esjnext`。保留 iOS、iPadOS 工程，未验证其编译和签名。软件中保留的 Anx 帮助、贡献者和第三方声明指向各自上游项目。G19 图标来自项目方，原始文件位于 docs/brand。

从 Alpha.3 起，由项目授权的 ESJ NEXT 原创代码、文档和 G19 品牌素材采用 [CC BY-NC-ND 4.0](LICENSE)。Anx Reader、Foliate-js、liquid_glass_widgets 及其他第三方内容保留各自条款与署名。
