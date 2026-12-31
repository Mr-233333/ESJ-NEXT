import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/settings_page/appearance.dart';
import 'package:anx_reader/page/settings_page/settings_page.dart';
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

String esjThemeModeLabel(L10n l, ThemeMode mode) => switch (mode) {
      ThemeMode.light => l.settingsLightMode,
      ThemeMode.dark => l.settingsDarkMode,
      ThemeMode.system => l.settingsSystemMode,
    };

class EsjAppearancePage extends StatelessWidget {
  const EsjAppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final prefs = Prefs();
    final systemReduceMotion = GlassAccessibilityData.of(context).reduceMotion;

    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => EsjDetailPage(
        title: l.settingsAppearance,
        children: [
          SettingsGroup(l.settingsAppearanceTheme, [
            esjSettingsTile(
              context,
              label: l.settingsAppearanceTheme,
              icon: CupertinoIcons.circle_lefthalf_fill,
              value: esjThemeModeLabel(l, prefs.themeMode),
              onTap: () => _pickTheme(context, l),
            ),
            _toggle(
              context,
              l.esjOledDark,
              CupertinoIcons.moon,
              prefs.trueDarkMode,
              (value) => prefs.trueDarkMode = value,
            ),
          ]),
          SettingsGroup(
              l.esjGlassMaterial,
              [
                for (final mode in GlassMaterial.values)
                  esjSettingsTile(
                    context,
                    key: ValueKey('glass-${mode.name}'),
                    icon: switch (mode) {
                      GlassMaterial.minimal =>
                        CupertinoIcons.leaf_arrow_circlepath,
                      GlassMaterial.standard => CupertinoIcons.circle_grid_3x3,
                      GlassMaterial.premium => CupertinoIcons.sparkles,
                    },
                    label: _qualityLabel(l, mode.name),
                    selected: prefs.glassMaterial == mode,
                    accessory: SizedBox(
                      width: 20,
                      height: 22,
                      child: prefs.glassMaterial == mode
                          ? Icon(CupertinoIcons.check_mark,
                              color: EsjTheme.accent(context), size: 17)
                          : null,
                    ),
                    onTap: () => prefs.glassMaterial = mode,
                  ),
              ],
              footer: const _GlassQualityStatus()),
          SettingsGroup(l.settingsAppearanceDisplay, [
            _toggle(context, l.eInkMode, CupertinoIcons.book, prefs.eInkMode,
                (value) => prefs.eInkMode = value,
                key: const ValueKey('component-eink')),
            _toggle(
              context,
              l.componentMotion,
              CupertinoIcons.waveform_path,
              prefs.componentMotion && !prefs.eInkMode && !systemReduceMotion,
              prefs.eInkMode || systemReduceMotion
                  ? null
                  : (value) => prefs.componentMotion = value,
              key: const ValueKey('component-motion'),
            ),
            esjSettingsTile(
              context,
              label: l.esjLegacyAppearance,
              icon: CupertinoIcons.slider_horizontal_3,
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => SettingsPageBody(
                    title: l.esjLegacyAppearance,
                    isMobile: true,
                    sections: const AppearanceSetting(),
                  ),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _toggle(BuildContext context, String label, IconData icon, bool value,
      ValueChanged<bool>? change,
      {Key? key}) {
    return esjSettingsTile(
      context,
      key: key,
      label: label,
      icon: icon,
      accessory: GlassSwitch(
        semanticLabel: label,
        value: value,
        onChanged: change,
        width: 50,
        activeColor: EsjTheme.accent(context),
        inactiveColor: EsjTheme.secondary(context).withValues(alpha: .22),
        quality: GlassQuality.standard,
        enableHaptics: false,
      ),
    );
  }

  void _pickTheme(BuildContext context, L10n l) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(l.settingsAppearanceTheme),
        actions: [
          for (final mode in ThemeMode.values)
            CupertinoActionSheetAction(
              child: Text(esjThemeModeLabel(l, mode)),
              onPressed: () async {
                Navigator.of(context).pop();
                await Prefs().saveThemeModeToPrefs(mode.name);
              },
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
      ),
    );
  }
}

String _qualityLabel(L10n l, String name) => switch (name) {
      'minimal' => l.esjGlassMinimal,
      'premium' => l.esjGlassPremium,
      _ => l.esjGlassStandard,
    };

class _GlassQualityStatus extends StatelessWidget {
  const _GlassQualityStatus();

  @override
  Widget build(BuildContext context) {
    final state = GlassAdaptiveScopeData.maybeOf(context);
    if (state == null) return const SizedBox.shrink();
    final l = L10n.of(context);
    final quality = state.effectiveQuality;
    final label = _qualityLabel(l, quality.name);
    final description = quality == EsjTheme.selectedQuality
        ? l.esjGlassEffective(label)
        : EsjTheme.prefersOpaque(context)
            ? l.esjGlassAccessible(label)
            : l.esjGlassReduced(label);
    return Semantics(liveRegion: true, child: Text(description));
  }
}
