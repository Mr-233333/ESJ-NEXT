import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/settings_page/developer/developer_options_page.dart';
import 'package:anx_reader/page/settings_page/subpage/log_page.dart';
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show showLicensePage;
import 'package:flutter/services.dart';
import 'package:pubspec_parse/pubspec_parse.dart';
import 'package:url_launcher/url_launcher.dart';

class EsjAboutPage extends StatefulWidget {
  const EsjAboutPage({super.key});

  @override
  State<EsjAboutPage> createState() => _EsjAboutPageState();
}

class _EsjAboutPageState extends State<EsjAboutPage> {
  late final _version = rootBundle
      .loadString('pubspec.yaml')
      .then((value) => Pubspec.parse(value).version.toString());
  DateTime? _lastTap;
  int _taps = 0;

  void _versionTap(String version) {
    Clipboard.setData(ClipboardData(text: version));
    final now = DateTime.now();
    if (_lastTap == null ||
        now.difference(_lastTap!) > const Duration(seconds: 2)) {
      _taps = 0;
    }
    _lastTap = now;
    if (++_taps < 7) return;
    _taps = 0;
    Prefs().developerOptionsEnabled = true;
    Navigator.of(context).push(CupertinoPageRoute<void>(
      builder: (_) => const DeveloperOptionsPage(),
    ));
  }

  Future<void> _link(String url) async {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication) ||
        !mounted) {
      return;
    }
    final l = L10n.of(context);
    await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
              title: Text(l.commonFailed),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l.commonOk),
                )
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    const repository = 'https://github.com/Mr-233333/ESJ-NEXT';

    return EsjDetailPage(
      title: l.appAbout,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 22),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset('assets/icon/G19.png',
                  width: 72, height: 72, cacheWidth: 288),
            ),
            const SizedBox(height: 10),
            Text('ESJ NEXT',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: EsjTheme.label(context))),
            FutureBuilder<String>(
              future: _version,
              builder: (context, snapshot) => snapshot.hasData
                  ? CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => _versionTap(snapshot.data!),
                      child: Text('${l.appVersion} ${snapshot.data}',
                          style: TextStyle(
                              fontSize: 13,
                              color: EsjTheme.secondary(context))),
                    )
                  : const SizedBox(height: 44),
            ),
          ]),
        ),
        SettingsGroup(l.esjDeveloper, [
          esjSettingsTile(context,
              label: 'Mr-233333', icon: CupertinoIcons.person_crop_circle),
          esjSettingsTile(context,
              label: 'GitHub',
              icon: CupertinoIcons.chevron_left_slash_chevron_right,
              onTap: () => _link(repository)),
          esjSettingsTile(context,
              label: l.esjFeedback,
              icon: CupertinoIcons.bubble_left,
              onTap: () => _link('$repository/issues')),
          esjSettingsTile(context,
              label: l.settingsAdvancedLog,
              icon: CupertinoIcons.doc_text,
              onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(builder: (_) => const LogPage()))),
        ]),
        SettingsGroup(
            l.esjAcknowledgements,
            [
              esjSettingsTile(context, label: 'Anx Reader · Foliate-js'),
              esjSettingsTile(context, label: 'liquid_glass_widgets · Flutter'),
              esjSettingsTile(
                context,
                label: l.appLicense,
                icon: CupertinoIcons.doc_text,
                onTap: () async {
                  final version = await _version;
                  if (!context.mounted) return;
                  showLicensePage(
                      context: context,
                      applicationName: 'ESJ NEXT',
                      applicationVersion: version);
                },
              ),
            ],
            footer: Text(l.esjLicenseSubtitle)),
      ],
    );
  }
}
