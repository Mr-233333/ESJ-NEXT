# Anx UI

ESJ NEXT 通过 path dependency 使用本包。通用控件从 [lib/anx_ui.dart](lib/anx_ui.dart) 导出，统计页的自适应布局在 [lib/home_layouts.dart](lib/home_layouts.dart)。

阅读器与部分设置仍使用这里的控件和着色器。原生 WebView 上方使用 `AnxBackdropScope(canSample: false)`。旧控件的 `liquid_glass_shader` 与新版应用壳的 `liquid_glass_widgets` 各自随代码保留对应许可。

- [字体授权](assets/licenses/Sans-OFL.txt)
- [liquid_glass_shader 许可](assets/licenses/liquid_glass_shader.txt)
- [透镜移植说明](lib/src/third_party/liquid_glass_widgets/README.md) · [MIT 许可](assets/licenses/liquid_glass_widgets.txt)

修改本包的 ARB 后，在本目录执行 `flutter gen-l10n` 并提交生成的 `lib/l10n/generated/`。宿主只会生成自己的本地化代码。
