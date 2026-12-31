import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class EsjTheme extends StatelessWidget {
  const EsjTheme({super.key, required this.child, this.grouped = false});

  final Widget child;
  final bool grouped;

  static const pageInset = 18.0;

  static bool dark(BuildContext context) =>
      !Prefs().eInkMode && Theme.of(context).brightness == Brightness.dark;

  static Color accent(BuildContext context) {
    if (Prefs().eInkMode) return const Color(0xff202125);
    return dark(context) ? const Color(0xffefa8b5) : const Color(0xff922743);
  }

  static Color background(BuildContext context, {bool grouped = false}) {
    final prefs = Prefs();
    if (prefs.eInkMode) return const Color(0xffffffff);
    if (dark(context)) {
      return prefs.trueDarkMode
          ? const Color(0xff000000)
          : const Color(0xff15161a);
    }
    return grouped ? const Color(0xfff2f3f6) : const Color(0xfffdfdfe);
  }

  static Color surface(BuildContext context) =>
      dark(context) ? const Color(0xff23252b) : const Color(0xffffffff);

  static Color label(BuildContext context) =>
      dark(context) ? const Color(0xfff0f1f4) : const Color(0xff202127);

  static Color secondary(BuildContext context) =>
      dark(context) ? const Color(0xffa7abb6) : const Color(0xff616775);

  static GlassQuality get selectedQuality => switch (Prefs().glassMaterial) {
        GlassMaterial.minimal => GlassQuality.minimal,
        GlassMaterial.standard => GlassQuality.standard,
        GlassMaterial.premium => GlassQuality.premium,
      };

  static bool prefersOpaque(BuildContext context) =>
      Prefs().eInkMode || MediaQuery.highContrastOf(context);

  static GlassAdaptiveScopeConfig adaptiveConfig(BuildContext context) {
    final ceiling =
        prefersOpaque(context) ? GlassQuality.minimal : selectedQuality;
    return GlassAdaptiveScopeConfig(
      minQuality: GlassQuality.minimal,
      initialQuality: ceiling,
      maxQuality: ceiling,
      allowStepUp: false,
      adaptToDisplayRefreshRate: true,
    );
  }

  static SystemUiOverlayStyle systemBars(BuildContext context) {
    final isDark = dark(context);
    final icons = isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: icons,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: const Color(0x00000000),
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion ||
        !Prefs().componentMotion ||
        Prefs().eInkMode;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(context),
      child: MediaQuery(
        data: media.copyWith(disableAnimations: reduceMotion),
        child: GlassAccessibilityScope(
          reduceMotion: reduceMotion,
          reduceTransparency: prefersOpaque(context),
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: dark(context) ? Brightness.dark : Brightness.light,
              primaryColor: accent(context),
              primaryContrastingColor: dark(context)
                  ? const Color(0xff2e1620)
                  : const Color(0xffffffff),
              scaffoldBackgroundColor: background(context, grouped: grouped),
            ),
            child: DefaultTextStyle(
              style: TextStyle(fontSize: 16, color: label(context)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.title, this.children, {super.key, this.footer});
  final String title;
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: GlassGroupedSection(
        margin: EdgeInsets.zero,
        shape: const LiquidRoundedSuperellipse(borderRadius: 21),
        color: EsjTheme.surface(context),
        surfaceStyle: GlassSurfaceStyle.solid,
        dividerIndent: 54,
        header: Semantics(
          header: true,
          child: Text(title,
              style: TextStyle(
                  color: EsjTheme.secondary(context),
                  fontWeight: FontWeight.w500)),
        ),
        footer: footer,
        children: children,
      ),
    );
  }
}

GlassListTile esjSettingsTile(
  BuildContext context, {
  required String label,
  IconData? icon,
  String? value,
  Widget? accessory,
  bool? selected,
  VoidCallback? onTap,
  Key? key,
}) {
  final chevron = Icon(CupertinoIcons.chevron_forward,
      color: EsjTheme.secondary(context), size: 14);
  return GlassListTile(
    key: key,
    leading: icon == null
        ? null
        : Icon(icon, size: 20, color: EsjTheme.accent(context)),
    contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 13, 15, 13),
    title: Semantics(selected: selected, child: Text(label)),
    titleStyle:
        TextStyle(fontSize: 16, height: 1.35, color: EsjTheme.label(context)),
    trailing: accessory ??
        (value == null
            ? (onTap == null ? null : chevron)
            : Row(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * .28),
                  child: Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14, color: EsjTheme.secondary(context))),
                ),
                const SizedBox(width: 6),
                chevron,
              ])),
    onTap: onTap,
  );
}
