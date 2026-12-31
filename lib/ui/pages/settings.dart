import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/settings_page/advanced.dart';
import 'package:anx_reader/page/settings_page/ai.dart';
import 'package:anx_reader/page/settings_page/appearance.dart';
import 'package:anx_reader/page/settings_page/developer/developer_options_page.dart';
import 'package:anx_reader/page/settings_page/narrate.dart';
import 'package:anx_reader/page/settings_page/reading.dart';
import 'package:anx_reader/page/settings_page/settings_page.dart';
import 'package:anx_reader/page/settings_page/storege.dart';
import 'package:anx_reader/page/settings_page/sync.dart';
import 'package:anx_reader/page/settings_page/translate.dart';
import 'package:anx_reader/ui/pages/about.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:anx_reader/utils/env_var.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class SettingsContent extends StatelessWidget {
  const SettingsContent({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);

    void open(Widget page) {
      Navigator.of(context)
          .push(CupertinoPageRoute<void>(builder: (_) => page));
    }

    GlassListTile section(IconData icon, String title, Widget child,
        {String? subtitle}) {
      return GlassListTile(
        leading: Icon(icon, color: EsjTheme.accent(context)),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: GlassListTile.chevron,
        onTap: () => open(
            SettingsPageBody(title: title, isMobile: true, sections: child)),
      );
    }

    return ListenableBuilder(
      listenable: Prefs(),
      builder: (context, _) => SliverList.list(children: [
        SettingsGroup(l.esjReadingExperience, [
          GlassListTile(
            leading: Icon(CupertinoIcons.circle_lefthalf_fill,
                color: EsjTheme.accent(context)),
            title: Text(l.settingsAppearanceTheme),
            subtitle: Text(switch (Prefs().themeMode) {
              ThemeMode.light => l.settingsLightMode,
              ThemeMode.dark => l.settingsDarkMode,
              ThemeMode.system => l.settingsSystemMode,
            }),
            trailing: GlassListTile.chevron,
            onTap: () => _showThemePicker(context, l),
          ),
          section(CupertinoIcons.paintbrush, l.settingsAppearance,
              const AppearanceSetting(),
              subtitle: l.settingsAppearanceDisplay),
          section(
              CupertinoIcons.book, l.settingsReading, const ReadingSettings(),
              subtitle: l.downloadFonts),
        ]),
        SettingsGroup(l.esjDataGroup, [
          section(CupertinoIcons.arrow_2_circlepath, l.settingsSync,
              const SyncSetting(),
              subtitle: '${l.settingsSyncWebdav} · ${l.exportAndImport}'),
          section(CupertinoIcons.archivebox, l.storage, const StorageSettings(),
              subtitle: l.storageInfo),
        ]),
        SettingsGroup(l.esjExtensions, [
          section(CupertinoIcons.headphones, l.settingsNarrate,
              const NarrateSettings()),
          section(CupertinoIcons.textformat, l.settingsTranslate,
              const TranslateSetting()),
          if (EnvVar.enableAIFeature)
            section(CupertinoIcons.sparkles, l.settingsAi, const AISettings()),
        ]),
        SettingsGroup(l.esjGeneral, [
          section(CupertinoIcons.slider_horizontal_3, l.settingsAdvanced,
              const AdvancedSetting()),
          if (Prefs().developerOptionsEnabled)
            GlassListTile(
              leading: Icon(CupertinoIcons.chevron_left_slash_chevron_right,
                  color: EsjTheme.accent(context)),
              title: Text(l.esjDeveloper),
              trailing: GlassListTile.chevron,
              onTap: () => open(const DeveloperOptionsPage()),
            ),
          GlassListTile(
            leading: Icon(CupertinoIcons.info_circle,
                color: EsjTheme.accent(context)),
            title: Text(l.appAbout),
            subtitle: const Text('ESJ NEXT'),
            trailing: GlassListTile.chevron,
            onTap: () => open(const EsjAboutPage()),
          ),
        ]),
      ]),
    );
  }

  void _showThemePicker(BuildContext context, L10n l) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(l.settingsAppearanceTheme),
        actions: [
          for (final (value, label) in [
            ('system', l.settingsSystemMode),
            ('light', l.settingsLightMode),
            ('dark', l.settingsDarkMode),
          ])
            CupertinoActionSheetAction(
              child: Text(label),
              onPressed: () async {
                Navigator.of(context).pop();
                await Prefs().saveThemeModeToPrefs(value);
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
