# Alpha.1 验收

## 范围与实现

独立 Android 包名为 `io.github.mr233333.esjnext`，显示名为 ESJ NEXT。版本 0.1.0-alpha.1+1。独立安装空间，支持与 Anx 共存，不会自动迁移原书库。仅供内部体验。保留上游 Android namespace、原生通道和历史数据迁移中的包名。关闭上游版本检查，避免原版更新误提示。

G19 的原始 SVG（含原 aria-label）和 PNG 在 docs/brand。传统启动器及设置使用原图，Android 自适应图标沿用原 SVG 渐变背景，去掉遮罩边框后将标志独立居中缩放到图层宽度的 49% 画布内，另提供单色层。明暗主题沿用 Anx 的颜色对比度计算与用户自选色，默认色为 #A21B39。

- 导航沿用 AnxNavigation、BottomBar 和宽屏侧栏。非首页按系统返回回到首页，工具页使用原生 Flutter 路由返回。AI 使用 showHomeAiSheet，不自动发送。
- 首页取原 tb_books 中已保存阅读位置或非零进度且未删除的前四本书，不受书库筛选影响。排序和上游最后阅读排序相同，依据 update_time。修改元数据也可能改变顺序。封面使用 BookCover，继续阅读走 pushToReadingPage，交由原内核恢复位置。
- 书库循环箭头调用 showSyncStatusBottomSheet。保留本地搜索、添加、过滤、标签和排序。书城与搜索只共享内存中的演示书目和详情弹层，不进入数据库。
- 统计 PeriodSummaryTile 已在 totalSeconds <= 0 时回退 0，迁移时保留。统计、设置和笔记借助 AppBar 获得主题对应的系统栏外观，未修改阅读器沉浸逻辑。

## 内测包

| 项目 | 实测值 |
|---|---|
| 应用代码提交 | 69c9223eedcf3a435970f921b3328d290195776b |
| 文件 | ESJ-NEXT-0.1.0-alpha.1-arm64-v8a.apk |
| APK SHA-256 | 9e400bf2617bc52a514d2f576afcc29c22dd989bdd47deb2b75fe2d8aaf170cd |
| debug 证书 SHA-256 | 5487be2bc8d81fc92e6bf60372797e7d0bd0cf26ee873483b9e7b5dc80b0908e |
| Android | minSdk 24，targetSdk 36，Flutter 引擎仅含 arm64-v8a。部分插件另带其他架构库。 |

apksigner verify 验证 v2 签名通过，zipalign -c -P 16 4 通过，压缩包 CRC 校验通过。aapt dump badging 核实中英文应用名、包名、版本和启动 Activity。aapt dump xmltree 核实两个 Provider 的 authority 和动态接收器权限均跟随新包名，启动 Activity 类仍为 com.anxcye.anx_reader.MainActivity。自适应图标含前景、背景及单色层。最终包为 98,038,660 字节。重新打包去除增量包空隙后，逐个比对全部 2,951 个解压文件，内容一致。

## 验证边界

- 修复后在项目根目录执行 `flutter test --no-pub --concurrency=3 -r expanded`，245 项通过、1 项跳过、0 项失败。跳过项需要显式启用本地 rclone 服务。测试期间未访问真实 WebDAV 服务器。
- 主项目首次回归 244 项通过、1 项跳过、1 项失败。新增首页图标缺少目录和中英文标签，导致开发者图标预览页越界。补齐后在 examples/reader_ui 运行 flutter test --no-pub -r expanded test/layout_gallery_test.dart test/line_icon_test.dart，9 项全部通过。
- flutter analyze 在上游为 2 条警告、181 条提示，本轮去重后为 2 条警告、172 条提示，均退出 1。最终复查原始输出为 348 条，每条恰好出现两次，文件名、行列和内容都与首次 174 条逐一匹配。忽略行号逐条比对未发现新增项。警告对应旧式 analyzer 插件及 third_party/webdav_client 对内部接口的引用。减少的 9 条中，8 条来自未导入的上游翻译整理脚本，1 条来自默认主题色改动。单独对三个测试文件使用 dart analyze 时，上游 custom_lint 插件启动 pub 失败，项目级对照以 flutter analyze 为准。
- 基线与命令见 [UPSTREAM.md](UPSTREAM.md)。上游 build_runner 报告 analyzer 语言版本偏旧，仍成功生成代码。Gradle 提示未来将停止支持现用工具版本。本轮未更新依赖锁。部分插件另需 Android SDK Platform 31、33、34。
- Linux 运行 sqflite_common_ffi 需要能按文件名 libsqlite3.so 加载 SQLite。云环境只有 libsqlite3.so.0，测试时使用工作区内临时同名软链接和 LD_LIBRARY_PATH。基线初次运行 221 通过、20 失败、1 跳过，补齐库名后覆盖所有失败用例的两个子集分别 20/20、6/6 通过。未设置 ANX_TEST_RCLONE，不连接同步服务。
- Flutter 组件测试用空书库、内存偏好和临时数据库，覆盖小屏浅色、宽屏暗色、切页、返回、首页工具、设置、检索与详情，未调用真实 AI。预览图为 390 × 844 逻辑像素下的 Flutter 测试渲染，使用 Noto 中文字体及非折射导航。未验证 Android 的系统字体、玻璃特效、状态栏或手势区域。
- 分别用原版和最终 APK 解出的内核资源验证，使用自制《灯塔日志》三章 EPUB 和本地无头 Chromium。拦截本地资源请求，在页面注入接收事件的 Flutter 桥接替身。390 × 820、1100 × 700 下均读出书名和三章目录，翻页进度增加，跨至第二章并翻页，按回传的 EPUB CFI 重开，位置一致。该检查不涉及 Android 选取文件、入库与 WebView 原生桥接。
- 未执行真机或模拟器安装、iOS 构建、ESJ 接入、外部 CI、真实服务连通或支付测试。

## S24 Ultra 待验收

1. 安装后确认名称、图标和原 Anx 共存。首次引导可以跳过。
2. 在四页间切换，检查底部安全区和返回键。书城打开作品详情，搜索“林”或“mira”，再试无匹配输入和收起键盘。
3. 在书库导入《灯塔日志》，查看目录、翻页并跳至第二章，返回书库。由首页继续阅读，重启后再次确认位置。
4. 依次打开统计、笔记、AI 弹层、设置和更多设置，确认都能返回。不需要填入凭证。分别检查明暗主题与横屏。
5. 覆盖安装要求相同包名、相同签名和不降低的版本号。临时 debug 密钥未提交，云环境重建后签名可能改变。签名不一致时先备份本地数据，再考虑卸载重装。

后续先处理真机回归，再决定是否启动动态章节探针。iOS App Groups、分享扩展与签名仍待专门验证。
