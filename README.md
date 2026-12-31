# ESJ NEXT

面向本地电子书与 ESJ Zone 的跨平台阅读应用。Alpha.1 是 Android 内部测试版，基于 Anx Reader 与其内置的 Foliate-js。书城与书城搜索使用六本原创演示书，未接入 ESJ 服务。

- 首页可继续阅读，已保存进度的书按上游最后阅读排序显示。统计、笔记、AI 快捷入口默认可见，右上角进入设置。
- 书库使用原有本地导入、阅读器、排序、分组、筛选、标签、笔记与高亮。顶部搜索查找本地书籍或笔记。循环箭头打开同步状态。
- 书城点封面看简介。底部搜索按演示书名或作者过滤。未设置真实账号、下载或支付入口。
- AI 与 WebDAV 沿用原实现，按需配置。内部测试请使用自制书和非敏感数据，避免与其他应用共用同步目录。

## 后续方向

保持 ESJ Helper 为独立工程。后续按真机反馈评估在线章节、统一书库、有界缓存、离线下载和 EPUB/TXT 导出。

## 构建与验收

- [上游版本、许可证与 Android 构建步骤](docs/UPSTREAM.md)
- [本轮测试记录与真机清单](docs/ALPHA-1.md)
- [工作约定](AGENTS.md) · [初始路线图](docs/BOOTSTRAP.md)

Android 测试包使用独立 applicationId `io.github.mr233333.esjnext`。保留 iOS、iPadOS 工程，未验证其编译和签名。软件中保留的 Anx 帮助、贡献者和第三方声明指向各自上游项目。G19 图标来自项目方，原始文件位于 docs/brand。

应用代码继承 [Anx Reader](https://github.com/Anxcye/anx-reader) 的 [MIT 许可](LICENSE) 与署名。第三方包和资源按各自条款使用。
