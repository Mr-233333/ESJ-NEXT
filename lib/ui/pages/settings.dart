import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/settings_page/advanced.dart';
import 'package:anx_reader/page/settings_page/ai.dart';
import 'package:anx_reader/page/settings_page/developer/developer_options_page.dart';
import 'package:anx_reader/page/settings_page/narrate.dart';
import 'package:anx_reader/page/settings_page/reading.dart';
import 'package:anx_reader/page/settings_page/settings_page.dart';
import 'package:anx_reader/page/settings_page/storege.dart';
import 'package:anx_reader/page/settings_page/sync.dart';
import 'package:anx_reader/page/settings_page/translate.dart';
import 'package:anx_reader/ui/pages/about.dart';
import 'package:anx_reader/ui/pages/appearance.dart';
import 'package:anx_reader/ui/pages/esj_account.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';

class SettingsContent extends StatelessWidget {
  const SettingsContent({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);

    void open(Widget page) {
      Navigator.of(context)
          .push(CupertinoPageRoute<void>(builder: (_) => page));
    }

    Widget section(IconData icon, String title, Widget child) {
      return esjSettingsTile(
        context,
        icon: icon,
        label: title,
        onTap: () => open(
            SettingsPageBody(title: title, isMobile: true, sections: child)),
      );
    }

    return ListenableBuilder(
      listenable: Prefs(),
      builder: (context, _) => SliverList.list(children: [
        const EsjAccountSetting(),
        SettingsGroup(l.esjReadingExperience, [
          esjSettingsTile(
            context,
            icon: CupertinoIcons.paintbrush,
            label: l.settingsAppearance,
            value: esjThemeModeLabel(l, Prefs().themeMode),
            onTap: () => open(const EsjAppearancePage()),
          ),
          section(
              CupertinoIcons.book, l.settingsReading, const ReadingSettings()),
        ]),
        SettingsGroup(l.esjDataGroup, [
          section(CupertinoIcons.arrow_2_circlepath, l.settingsSync,
              const SyncSetting()),
          section(
              CupertinoIcons.archivebox, l.storage, const StorageSettings()),
        ]),
        SettingsGroup(l.esjExtensions, [
          section(CupertinoIcons.headphones, l.settingsNarrate,
              const NarrateSettings()),
          section(CupertinoIcons.textformat, l.settingsTranslate,
              const TranslateSetting()),
          section(CupertinoIcons.sparkles, l.settingsAi, const AISettings()),
        ]),
        SettingsGroup(l.esjGeneral, [
          section(CupertinoIcons.slider_horizontal_3, l.settingsAdvanced,
              const AdvancedSetting()),
          if (Prefs().developerOptionsEnabled)
            esjSettingsTile(
              context,
              icon: CupertinoIcons.chevron_left_slash_chevron_right,
              label: l.esjDeveloper,
              onTap: () => open(const DeveloperOptionsPage()),
            ),
          esjSettingsTile(
            context,
            icon: CupertinoIcons.info_circle,
            label: l.appAbout,
            onTap: () => open(const EsjAboutPage()),
          ),
        ]),
      ]),
    );
  }
}
