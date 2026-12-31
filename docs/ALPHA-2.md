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
