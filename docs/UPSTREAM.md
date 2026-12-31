# 上游与依赖来源

## Alpha.1 基座记录

已将 [Anx Reader v1.15.0-beta.13](https://github.com/Anxcye/anx-reader/tree/5730f3c04689dc424a494c7fc4069e9c259290f9) 的应用源码快照导入本仓库。原版为 1.15.0+6386。用 git ls-remote 与发行标签源码包的 git get-tar-commit-id 交叉核对，未从主分支浮动取码。

| 对照 | 完整 commit | Flutter | pubspec.lock SHA-256 |
|---|---|---|---|
| v1.14.0 | 356b7183e8463e7c60d84a72502d0055e55a19fd | 3.35.3 | b7c9a51126e1b7fa03f419607b6733956bd1b776b040fb519199ffaa89417a0f |
| v1.15.0-beta.13 | 5730f3c04689dc424a494c7fc4069e9c259290f9 | 3.47.9 | 8396c2095a7b1d6309cf1886c0c8bda9d74a606de657e5cd6896ca28fc000d66 |

两版根许可证均为 MIT。稳定版工具版本见上游 setup.yaml，Beta 见 .github/flutter-version。Beta 已拆出 examples/reader_ui 与 packages/anx_platform_plugins，可直接复用浮动导航、侧栏、弹层与主题配置。只对 Beta 进行编译。导入时保留上游平台目录、测试、内置阅读器源码与 dist、path 包和锁文件。未启用上游发布工作流，未引入宣传截图。主项目沿用原包名 anx_reader 及原生类命名空间。Android 安装标识由 Gradle applicationId 独立设置。

## 许可与边界

- Anxcye 的版权及完整 MIT 许可保存在 [Anx-Reader.txt](../assets/notices/Anx-Reader.txt) 中。G19 为项目自有品牌，Alpha.3 起其授权范围见[项目许可证](../LICENSE)。
- assets/foliate-js 是随上述 commit 一同锁定的修改版。该目录 README 标注 johnfactotum/foliate-js 和 readest/foliate-js 为 MIT，未提供独立基线 SHA。保留 package.json 的 ISC 字段，不据此改写原作者许可。两个项目的 LICENSE 文本一致。保留 PDF.js、Babel 的内嵌声明与 dist 许可。补充 [Foliate](https://github.com/johnfactotum/foliate-js)、[fflate](https://github.com/101arrowz/fflate)、[zip.js](https://github.com/gildas-lormeau/zip.js)、[Prism](https://github.com/PrismJS/prism/tree/v1.29.0) 的许可。
- assets/README.md 保留上游 Pixabay 来源清单。思源宋体随附 [Adobe OFL](https://github.com/adobe-fonts/source-han-serif/blob/release/LICENSE.txt)。UI 包 assets/licenses 保留 Sans OFL 及两份玻璃组件声明。
- third_party 中 webdav_client 为 BSD-3-Clause，googleai_dart 与 langchain_google 为 MIT。Git fork 固定到 pubspec.lock 的 resolved-ref，flutter_inappwebview 为 Apache-2.0，flutter_tts、flutter_heatmap_calendar、staggered_reorderable、share_handler_android、langchain_dart 为 MIT。
- 以上为内部测试核对。正式再分发前仍须复核精简字体的修改及保留名称、上游图标、背景素材、内嵌 JS 具体版本和完整依赖声明。Windows 运行时 DLL 不作为 Android 项目交付内容。

- Alpha.3 固定 [liquid_glass_widgets 1.35.0](https://pub.dev/packages/liquid_glass_widgets/versions/1.35.0)，保留[原库 MIT 许可](../assets/notices/liquid_glass_widgets.txt)。

## Alpha.4 平台范围

Android 与 iOS/iPadOS 是当前应用目标。Alpha.4 移除了原版的桌面、鸿蒙、Flutter Web 工程及 Apache-2.0 的 CEF 封装。移动端继续使用 Anx 的 flutter_inappwebview fork 和 Foliate-js。ARM64 候选由现有 GitHub Actions 工作流构建。

## Alpha.1 在 Linux 上构建 Android 的历史记录

使用 Flutter 3.47.9（c197ca5199e9ee5661e865596c9c07294dfab51c）、Dart 3.13.7、JDK 17、Android SDK 36、Build Tools 35/36、NDK 28.2.13676358、CMake 3.22.1。Gradle 8.14、AGP 8.11.1、Kotlin 2.2.20。Flutter Linux x64 官方包 SHA-256 为 25ed8c3c29d51a7353f2a944310b478af8214920639524b19c50a19e6c044c5a。

以下命令记录 Alpha.1 当时在云主机上的 Android 构建过程。上游 build-android.yaml 在生成代码后使用自有密钥构建 release 和 split-per-abi。本轮使用本机生成的 Android debug 签名，无需 key.properties 或外部 CI。

```sh
flutter pub get --enforce-lockfile
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
flutter analyze --no-pub
flutter test --no-pub --concurrency=2 -r expanded
flutter build apk --no-pub --debug --target-platform android-arm64
sha256sum build/app/outputs/flutter-apk/app-debug.apk
```

原始基线位于 1b4c4400a2f087124a67623200eb9de8075214d4。另在原版标签解压目录按上述步骤完成了独立 arm64 debug 构建，本次原版 APK 的 SHA-256 为 91789c5a8671844512eb1f0e550814e97f55e99c3ca21befa67b8fbc5fa56995。签名和构建环境会影响文件字节，哈希仅用于核对本轮产物。
