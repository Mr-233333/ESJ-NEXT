# Alpha.2 · Android 验收

候选版本 `0.1.0-alpha.2+2`，包名 `io.github.mr233333.esjnext`。只在 GitHub Actions 生成 ARM64 Release。Alpha.1 使用临时 debug 证书，不能直接覆盖安装。请先备份书库、进度和笔记，确认可恢复后再决定是否迁移。

## 导航改动

- 旧版切换标签会重新播放 BottomBar 的入场动画。在 390 × 740 组件测试中，点搜索后首帧底栏中心从 699 移至 823。现在切换标签复用底栏、滚动控制器及镜头的运动状态。页面仍只挂载一个。若下滚已隐藏导航，通过系统返回等方式离开时才重置隐藏状态。
- 点击或拖动释放只在选择改变后请求一次系统 selectionClick。重选、取消、系统返回或启用减少振动时不请求触感。平台拒绝时保持静默。原有拖动、折射和弹簧参数保持不变。
- 另查到统计卡片翻转详情会调用 medium，失败时可回退 doubleBuzz。没有该路径的真机反馈，保留原行为。未改动警告、错误和阅读器。
- S24 Ultra 待验收：单击与跨项快切、重选、拖动与取消、上下滑动隐藏后返回、系统与应用触感开关、键盘、深色和恢复书库阅读。组件测试无法证明真机 GPU 效果或触感强度。

## 签名和交付

长期证书 SHA-256 为 `4fac3a5741a467942ec864e415355ba1cab28dabcd81736fb3378a74fc682206`，别名 `esj-next`。只在签名步骤传入四个 Repository Secrets。Gradle 按 ABI 产出一份待签名的 Release 中间文件，随后用 Android Build Tools 的 apksigner 签名。签名前后分别核对公开证书。临时 JKS 在步骤结束时删除，校验失败禁止上传。

仅经批准的 Mr-233333 在 dev 推送候选改动且提交消息含 `[alpha-apk]` 时执行。登录 GitHub，在对应提交的 Actions 运行页下载 Artifacts 区的 ZIP，解压取得 APK 与 SHA256SUMS.txt。请求保留 30 天，以 GitHub 实际到期时间为准。普通文档更新不触发构建。

## 体积基准

[Anx Reader v1.15.0-beta.13](https://github.com/Anxcye/anx-reader/releases/tag/v1.15.0-beta.13) 的 GitHub Release 元数据中，`Anx-Reader-android-1.15.0-beta.13-arm64-v8a.apk` 为 28,690,183 字节，SHA-256 为 `39ce09fabc5c88f9b637275279fd54ca7ce3d5c56270979ab25c48efd36f524c`。工作流摘要按压缩字节数统计库、字体、图片、Foliate、DEX 和资源，并列出最大条目。Alpha.1 的 98,038,660 字节为 debug 版本，仅作历史记录。

## 2026-12-31 候选实测

- [候选提交 04c2249f3e49adb44069eb61c17e77ac075d31d2](https://github.com/Mr-233333/ESJ-NEXT/commit/04c2249f3e49adb44069eb61c17e77ac075d31d2)，作者 Mr-233333，提交者 web-flow，GitHub Verified。树 `ceb8ae84e3fd416b90feeccee3a8b42522bf1316` 与提交前暂存树一致。
- [Actions 52908165774](https://github.com/Mr-233333/ESJ-NEXT/actions/runs/52908165774) 一次成功。[Artifact ZIP](https://github.com/Mr-233333/ESJ-NEXT/actions/runs/52908165774/artifacts/18306654871) 名为 `ESJ-NEXT-0.1.0-alpha.2-arm64-v8a-04c2249f3e49adb44069eb61c17e77ac075d31d2`，到期时间 2027-01-30 05:35:13 UTC。
- ZIP 共 30,044,476 字节，SHA-256 为 `bdb8487c588625ccbe887e9aee6c7aa85612e58fd28f6e9015e11c41627817c6`。通过 GitHub 连接器回读，内容只有 APK 和 SHA256SUMS.txt。
- `ESJ-NEXT-0.1.0-alpha.2-arm64-v8a.apk` 共 **30,044,067 字节**，SHA-256 为 `367d5c5fe51248d2e8409414868a6230a67dd08166e6aae41744620e6ca9047c`。文件校验和与解压后 apksigner 复验通过，签名与本页长期指纹一致。CI 核实包名、versionCode 2、versionName 0.1.0-alpha.2、仅 arm64-v8a、非 debuggable、AOT 库和 ZIP 对齐。
- 本地验证包括 git diff --check、actionlint、签名缺项与无效编码的失败路径、模拟 ZIP 架构检查及导航组件测试。4 项导航测试通过，补充自动隐藏场景后定向复测通过。Actions 在实际候选提交上再次通过导航测试。未在开发容器中构建 APK，真机触感和动画仍待验收。

与已下载并按官方 SHA-256 核对的上游 ARM64 Release 相比，APK 增加 1,353,884 字节（4.72%）。其中 G19.png 增加 888,413 字节，META-INF 增加 237,629 字节，res 增加 202,457 字节，libapp.so 增加 13,825 字节。未裁剪字体、阅读器和其他功能。

| APK 分组 | 压缩后字节数 |
|---|---:|
| lib/arm64-v8a | 14,050,741 |
| 图片 | 7,213,334 |
| 字体 | 4,359,655 |
| Foliate 和 PDF.js（不含已计入上方的图片、字体） | 1,312,885 |
| DEX | 1,180,075 |
| Android 资源 | 747,907 |
| ZIP 结构及签名块等开销 | 645,178 |
| 其他 assets | 274,353 |
| 其他条目 | 259,939 |
