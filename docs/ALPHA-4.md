# Alpha.4 · 工程清理

版本为 `0.1.0-alpha.4+5`。基线为 Alpha.3.1 的 `f8156230`。

- 应用目标收缩为 Android 与 iOS/iPadOS。删除 Linux、macOS、Windows、鸿蒙、Flutter Web 工程、专属脚本、窗口管理和 CEF/WebView2 分支。
- 移除 Anx 购买、恢复购买、捐赠和废弃的上游更新入口。删除独立预览、演示路由及只用于这些功能的资源。保留实际使用的本地 UI 包、iOS SQLite FFI 和兼容旧备份所需的移动端存储逻辑。
- 移除直接依赖 `desktop_drop`、`window_manager`、`screen_retriever`、`webview_cef`、三项 `in_app_purchase` 包及 `asn1lib`。同时清理无调用的 `flutter_gen_runner`、`flutter_html`、`flutter_reorderable_grid_view`、`pretty_dio_logger`、`dio_intercept_to_curl`、`flutter_gemini` 和根包的 `web_socket_channel` 声明。保留现有阅读 WebView、语言模型兼容补丁及旧阅读控件仍使用的 `liquid_glass_shader`。
- Alpha.3.1 新界面的三档材质、动画和布局作为验收基线。背景及设置开关的一致性留到 Alpha.4.1。现有上游许可和 ESJ NEXT 原创内容的 CC BY-NC-ND 4.0 继续适用。

Android ARM64 候选由 [Android Alpha](https://github.com/Mr-233333/ESJ-NEXT/actions/workflows/android-alpha.yml) 构建和签名。待覆盖安装验收书库、进度与设置，以及导航、三档材质、EPUB 导入阅读和常用扩展功能。iOS 保留工程，编译与真机验证另行安排。
