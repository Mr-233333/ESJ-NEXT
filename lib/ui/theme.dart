import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class EsjTheme extends StatelessWidget {
  const EsjTheme({super.key, required this.child});

  final Widget child;

  static bool dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color accent(BuildContext context) =>
      dark(context) ? const Color(0xfff0a1ae) : const Color(0xff972741);

  static Color background(BuildContext context) =>
      dark(context) ? const Color(0xff141416) : const Color(0xfff6f5f3);

  static Color surface(BuildContext context) =>
      dark(context) ? const Color(0xff212124) : const Color(0xffffffff);

  static Color label(BuildContext context) =>
      dark(context) ? const Color(0xfff4f1ef) : const Color(0xff222023);

  static Color secondary(BuildContext context) =>
      dark(context) ? const Color(0xffbdb7bb) : const Color(0xff666168);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final reduceMotion = !Prefs().componentMotion || Prefs().eInkMode;
    return MediaQuery(
      data: media.copyWith(
          disableAnimations: media.disableAnimations || reduceMotion),
      child: CupertinoTheme(
        data: CupertinoThemeData(
          brightness: Theme.of(context).brightness,
          primaryColor: accent(context),
          scaffoldBackgroundColor: background(context),
        ),
        child: DefaultTextStyle(
          style: TextStyle(fontSize: 16, color: label(context)),
          child: child,
        ),
      ),
    );
  }
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.title, this.children, {super.key});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: GlassGroupedSection(
        surfaceStyle: GlassSurfaceStyle.solid,
        header: Semantics(
            header: true,
            child: Text(title,
                style: TextStyle(
                    color: EsjTheme.secondary(context),
                    fontWeight: FontWeight.w600))),
        children: children,
      ),
    );
  }
}
