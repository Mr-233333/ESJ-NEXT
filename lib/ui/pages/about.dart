import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/settings_page/developer/developer_options_page.dart';
import 'package:anx_reader/page/settings_page/subpage/log_page.dart';
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show showLicensePage;
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:pubspec_parse/pubspec_parse.dart';
import 'package:url_launcher/url_launcher.dart';

class EsjAboutPage extends StatefulWidget {
  const EsjAboutPage({super.key});

  @override
  State<EsjAboutPage> createState() => _EsjAboutPageState();
}

class _EsjAboutPageState extends State<EsjAboutPage> {
  final _title = GlassLargeTitleController();
  late final _version = rootBundle
      .loadString('pubspec.yaml')
      .then((value) => Pubspec.parse(value).version.toString());
  DateTime? _lastTap;
  int _taps = 0;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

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

    return EsjTheme(
      child: GlassScaffold(
        backgroundColor: EsjTheme.background(context),
        statusBarStyle: GlassStatusBarStyle.auto,
        appBar: GlassAppBar.pinned(
            title: Text(l.appAbout), largeTitleController: _title),
        body: EsjScroll(
          title: l.appAbout,
          controller: _title,
          sliver: SliverList.list(children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 30),
              child: Column(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset('assets/icon/G19.png',
                      width: 88, height: 88, cacheWidth: 352),
                ),
                const SizedBox(height: 15),
                const Text('ESJ NEXT',
                    style:
                        TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                FutureBuilder<String>(
                  future: _version,
                  builder: (context, snapshot) => snapshot.hasData
                      ? CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => _versionTap(snapshot.data!),
                          child: Text('${l.appVersion} ${snapshot.data}',
                              style: TextStyle(
                                  fontSize: 14,
                                  color: EsjTheme.secondary(context))),
                        )
                      : const SizedBox(height: 44),
                ),
              ]),
            ),
            SettingsGroup(l.esjDeveloper, [
              const GlassListTile(
                  leading: Icon(CupertinoIcons.person_crop_circle),
                  title: Text('Mr-233333')),
              GlassListTile(
                leading:
                    const Icon(CupertinoIcons.chevron_left_slash_chevron_right),
                title: const Text('GitHub'),
                trailing: GlassListTile.chevron,
                onTap: () => _link(repository),
              ),
              GlassListTile(
                leading: const Icon(CupertinoIcons.bubble_left),
                title: Text(l.esjFeedback),
                trailing: GlassListTile.chevron,
                onTap: () => _link('$repository/issues'),
              ),
              GlassListTile(
                leading: const Icon(CupertinoIcons.doc_text),
                title: Text(l.settingsAdvancedLog),
                trailing: GlassListTile.chevron,
                onTap: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(builder: (_) => const LogPage())),
              ),
            ]),
            SettingsGroup(l.esjAcknowledgements, [
              const GlassListTile(
                  title: Text('Anx Reader · Foliate-js'),
                  subtitle: Text('liquid_glass_widgets · Flutter')),
              GlassListTile(
                leading: const Icon(CupertinoIcons.doc_text),
                title: Text(l.appLicense),
                subtitle: Text(l.esjLicenseSubtitle),
                trailing: GlassListTile.chevron,
                onTap: () async {
                  final version = await _version;
                  if (!context.mounted) return;
                  showLicensePage(
                      context: context,
                      applicationName: 'ESJ NEXT',
                      applicationVersion: version);
                },
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
