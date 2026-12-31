# ESJ NEXT

ESJ NEXT 是面向 ESJ Zone 与本地电子书的独立跨平台阅读应用计划，目标支持 Android、iOS 和 iPadOS。

> 当前阶段：项目初始化与技术验证。尚未提供可安装版本，不代表已有功能完成。

## 产品方向

- 统一书城、书库、在线阅读和本地 EPUB/TXT 阅读。
- 支持有界章节缓存、离线下载及 EPUB/TXT 导出。
- 优先复用成熟的阅读器能力，包括阅读设置、笔记、统计、TTS、可选 AI 和 WebDAV 同步。
- 采用流畅、清晰的现代自适应界面与独立的项目视觉设计。

## 技术方向

首选 Flutter + [Anx Reader](https://github.com/Anxcye/anx-reader) + [Foliate-js](https://github.com/johnfactotum/foliate-js)，待基础构建、动态章节和双平台兼容性验证通过后锁定上游基线。

## 开发

- [Agent 工作约定](AGENTS.md)
- [初始开发与验收](docs/BOOTSTRAP.md)

ESJ NEXT 与 ESJ Helper 是独立工程；仅在许可允许时复用相关成果。项目尚未完成上游及第三方授权审计，正式许可证将在代码基线确认后确定。
